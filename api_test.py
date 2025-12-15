import requests
import json
import base64
import time
import threading
import pyaudio

# sseclient-py, not the built-in sseclient
from sseclient import SSEClient

# --- KONFIGURATION ---
# Die URL muss mit der aus Ihrem Flutter-Code übereinstimmen
LT_BASE_URL = "https://lt2srv-backup.iar.kit.edu"
API_ENDPOINT = "webapi"

# WICHTIG: Tragen Sie hier Ihren gültigen Token ein.
# Der "401 Not authorized"-Fehler kam, weil der Token hier (oder im Flutter-Code)
# leer, falsch oder abgelaufen war.
LT_AUTH_TOKEN = "6muzbP3P-PAm8Zlg8cG0-4H3M-AfFLFvatzmNsr8Wdk=|1766330179|ulksl@student.kit.edu"

# Audio-Konfiguration (muss mit der API übereinstimmen)
SAMPLE_RATE = 16000
CHANNELS = 1
FORMAT = pyaudio.paInt16  # Entspricht PCM 16-bit
CHUNK_SIZE = 4096         # Wie viele Audio-Frames pro Puffer gelesen werden

# --- GLOBALE VARIABLEN ---
session_id = None
stream_id = None
# Stellt sicher, dass das Skript sauber beendet wird
stop_streaming_flag = threading.Event()

def start_lt_session():
    """
    Startet eine neue Session mit dem LT-Server und holt die session_id und stream_id.
    Das entspricht der `startSession`-Methode in Ihrem Dart-Code.
    """
    global session_id, stream_id
    
    # Der LT-Server erwartet ein doppelt-kodiertes JSON
    inner_json = json.dumps({"bot": "bot"})
    payload = json.dumps(inner_json)
    
    url = f"{LT_BASE_URL}/{API_ENDPOINT}/start_dialog"
    headers = {
        'Content-Type': 'application/json; charset=utf-f',
        'Cookie': f'_forward_auth={LT_AUTH_TOKEN}'
    }

    print("1. Fordere neue Session vom LT-Server an...")
    try:
        response = requests.post(url, headers, data=payload)

        if response.status_code == 200:
            # Die Antwort ist ein einfacher String: "session_id stream_id"
            parts = response.text.split()
            if len(parts) == 2:
                session_id, stream_id = parts[0], parts[1]
                print(f"   -> Erfolg! Session ID: {session_id}, Stream ID: {stream_id}")
                return True
        
        print(f"   -> FEHLER beim Starten der Session: {response.status_code} {response.text}")
        return False
    except requests.exceptions.RequestException as e:
        print(f"   -> FEHLER: Netzwerkproblem - {e}")
        return False

def listen_for_translations():
    """
    Lauscht auf dem SSE-Kanal auf eingehende Übersetzungen vom Server.
    Läuft in einem eigenen Thread, um das Senden nicht zu blockieren.
    """
    if not session_id:
        return

    url = f"{LT_BASE_URL}/{API_ENDPOINT}/stream?channel={session_id}"
    headers = {'Cookie': f'_forward_auth={LT_AUTH_TOKEN}'}
    
    print("\n3. Lausche auf Übersetzungen (SSE-Stream)...")
    
    try:
        client = SSEClient(url, headers=headers)
        for event in client.events():
            if stop_streaming_flag.is_set():
                break # Beenden, wenn das Hauptprogramm endet
            if event.data:
                try:
                    # Versuche, die Nachricht als JSON zu formatieren (für schönere Ausgabe)
                    data = json.loads(event.data)
                    print(f"\n[Übersetzung empfangen]:\n{json.dumps(data, indent=2, ensure_ascii=False)}\n")
                except json.JSONDecodeError:
                    # Falls es kein valides JSON ist, einfach roh ausgeben
                    print(f"\n[Übersetzung empfangen]: {event.data}\n")

    except requests.exceptions.RequestException as e:
        print(f"FEHLER im Übersetzungs-Stream: {e}")
    print("Listener für Übersetzungen wurde beendet.")


def stream_microphone_audio():
    """
    Nimmt Audio vom Mikrofon auf und streamt es kontinuierlich zum LT-Server.
    """
    if not session_id or not stream_id:
        return

    url = f"{LT_BASE_URL}/{API_ENDPOINT}/{session_id}/{stream_id}/append"
    headers = {
        'Content-Type': 'application/json; charset=utf-8',
        'Cookie': f'_forward_auth={LT_AUTH_TOKEN}'
    }

    # --- START-Kommando senden ---
    print("\n2. Sende START-Kommando...")
    start_payload = json.dumps(json.dumps({'controll': "START"}))
    requests.post(url, headers=headers, data=start_payload)

    # --- Audio-Stream öffnen ---
    audio = pyaudio.PyAudio()
    stream = audio.open(format=FORMAT,
                        channels=CHANNELS,
                        rate=SAMPLE_RATE,
                        input=True,
                        frames_per_buffer=CHUNK_SIZE)
    
    print("\n4. Audio-Streaming gestartet. Sprechen Sie jetzt. (Beenden mit Ctrl+C)")
    
    last_end_time = 0.0
    try:
        while not stop_streaming_flag.is_set():
            # Audio-Chunk vom Mikrofon lesen
            data = stream.read(CHUNK_SIZE)
            
            # Zeitstempel berechnen
            s = last_end_time
            e = s + (len(data) / (SAMPLE_RATE * 2)) # 2 bytes per sample for 16-bit
            last_end_time = e

            # Daten für den Server vorbereiten (Base64-kodiert)
            encoded_audio = base64.b64encode(data).decode('ascii')
            payload_dict = {
                "b64_enc_pcm_s16le": encoded_audio,
                "start": s,
                "end": e
            }
            # Doppelt-kodieren
            payload = json.dumps(json.dumps(payload_dict))
            
            # Senden (ohne auf Antwort zu warten, um den Stream nicht zu blockieren)
            threading.Thread(target=requests.post, args=(url,), kwargs={'headers': headers, 'data': payload}).start()
            
    except KeyboardInterrupt:
        print("\n-> KeyboardInterrupt empfangen. Beende Streaming...")
    finally:
        # --- Aufräumen ---
        stop_streaming_flag.set()
        stream.stop_stream()
        stream.close()
        audio.terminate()
        
        # --- END-Kommando senden ---
        print("\n5. Sende END-Kommando...")
        end_payload = json.dumps(json.dumps({'controll': "END"}))
        requests.post(url, headers=headers, data=end_payload)
        print("Sitzung sauber beendet.")


if __name__ == '__main__':
    if start_lt_session():
        # Starte den Thread, der auf Übersetzungen lauscht
        listener_thread = threading.Thread(target=listen_for_translations)
        listener_thread.daemon = True
        listener_thread.start()
        
        # Starte das Audio-Streaming im Haupt-Thread
        stream_microphone_audio()
        
        # Warte auf das Ende des Listener-Threads
        listener_thread.join()
