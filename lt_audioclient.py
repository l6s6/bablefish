import requests
import json

url = "https://lt2srv.iar.kit.edu"
api = 'webapi'
token = '6muzbP3P-PAm8Zlg8cG0-4H3M-AfFLFvatzmNsr8Wdk=|1766330179|ulksl@student.kit.edu'

def send_start(url, sessionID, streamID, show_on_website, save_path, website_title, meta, access, api, token):
    print("Start sending audio")
    data={'controll':"START"}
    if show_on_website:
        data["type"] = "lecture"
        data["name"] = website_title
    if meta:
        data["meta"] = meta
    if access:
        data["access"] = access
    if save_path != "":
        data["directory"] = save_path
    info = requests.post(url + "/"+api+"/" + sessionID + "/" + streamID + "/append", json=json.dumps(data), cookies={'_forward_auth': token})
    if info.status_code != 200:
        print(res.status_code,res.text)
        print("ERROR in starting session")
        sys.exit(1)

def send_end(url, sessionID, streamID, api, token):
    print("Sending END.")
    data={'controll': "END"}
    res = requests.post(url + "/"+api+"/" + sessionID + "/" + streamID + "/append", json=json.dumps(data), cookies={'_forward_auth': token})
    if res.status_code != 200:
        print(res.status_code,res.text)
        print("ERROR in sending END message")
        sys.exit(1)

def send_session(url, sessionID, streamID, audio_source, show_on_website, upload_video, translate_link, save_path, website_title, meta, access, timeout, api, token, absolute_timestamps, memory_words, send_opus):
    if send_opus:
        import opuslib

        encoder = opuslib.Encoder(SAMPLE_RATE, CHANNELS, 'audio')
        #decoder = opuslib.Decoder(SAMPLE_RATE, CHANNELS)
    else:
        encoder = None

    try:
        start_time = time.time()
        send_start(url, sessionID, streamID, show_on_website, save_path, website_title, meta, access, api, token)

        start_time = time.monotonic()

        t = Thread(target=read_text,
                   args=(args.url, sessionID, streamID, args.print, args.output_file, start_time, args.api, args.token, args.titanic_ip, args.generate_video, args.save_video))
        t.daemon = True
        t.start()

        print("Requesting worker informations")
        data={'controll':"INFORMATION"}
        info = requests.post(args.url + "/"+args.api+"/" + sessionID + "/" + streamID + "/append", json=json.dumps(data), cookies={'_forward_auth': args.token})
        if info.status_code != 200:
            print(info.status_code,info.text)
            print("ERROR in requesting worker information")
            sys.exit(1)

        if memory_words is not None:
            send_memory(url, sessionID, streamID, api, token, memory_words)
        if translate_link:
            send_link(audio_source, url, sessionID, streamID, api, token)
        elif not upload_video:
            last_end = 0
            while timeout is None or time.time()-start_time<timeout:
                last_end = send_audio(last_end, audio_source, url, sessionID, streamID, api, token, raise_interrupt=timeout is None,absolute_timestamps=absolute_timestamps, encoder=encoder)
        else:
            send_video(audio_source.url, url, sessionID, streamID, api, token)
    except KeyboardInterrupt:
        print("Caught KeyboardInterrupt")

    time.sleep(1)
    send_end(url, sessionID, streamID, api, token)

    t.join()

def set_graph():
    print("Requesting new session id")
    res = requests.post(url + "/"+api+"/startsession", cookies={'_forward_auth': token})
    if res.status_code != 200:
        print(res.status_code,res.text)
        print("ERROR in creating new session")
        sys.exit(1)
    sessionID = res.text
    print("ID:",sessionID)

    print("Adding new stream")
    res = requests.post(url + "/"+api+"/" + sessionID + "/addstream", cookies={'_forward_auth': token})
    if res.status_code != 200:
        print(res.status_code,res.text)
        print("ERROR in adding stream to session")
        sys.exit(1)
    streamID = res.text
    print("Stream:",streamID)

    mt = args.run_mt

    print("Setting graph")
    g = {}
    g["user:"+streamID] = ["log", "asr:0"]
    g["asr:0"] = ["log", "api"]
    if mt:
        g["asr:0"].append("mt:0")
        g["mt:0"] = ["log", "api"]
    res = requests.post(url + "/"+api+"/" + sessionID + "/setgraph", json=json.dumps(g), cookies={'_forward_auth': token});
    if res.status_code != 200:
        print(res.status_code,res.text)
        print("ERROR in setting graph")
        sys.exit(1)

    

def run_session():
    sessionID, streamID = set_graph()

    #send_session(args.url, sessionID, streamID, audio_source, args.show_on_website, args.upload_video, args.translate_link, args.save_path, args.website_title, args.meta, args.access, args.timeout, args.api, args.token, args.absolute_timestamps, args.memory_words, args.send_opus)

def get_available_languages(args):
    info = requests.post(args.url + "/"+args.api+"/list_available_languages", cookies={'_forward_auth': args.token})
    if info.status_code != 200:
        print(info.status_code,info.text)
        print("ERROR in listing languages")
        sys.exit(1)
    return info.json()

def print_active_sessions():
    info = requests.get(args.url + "/"+args.api+"/get_active_sessions", cookies={'_forward_auth': args.token})
    if info.status_code != 200:
        print(info.status_code,info.text)
        print("ERROR in listing active sessions")
        sys.exit(1)
    sessions = info.json()
    if len(sessions) == 0:
        print("No sessions found")
    for s in sessions:
        s = json.loads(s)
        if "session" in s and "host" in s:
            print("Session:",s["session"],"Host:",s["host"])
        else:
            print(s)


def parse():
    parser = argparse.ArgumentParser()

    parser.add_argument("-u",
                        "--url",
                        default="https://lt2srv-backup.iar.kit.edu",
                        help="Where to send the audio to")

    parser.add_argument('--token', help='Webapi access token for authentication', default=None)

    parser.add_argument('-i', '--input', help="Which input type should be used", choices=['portaudio', 'ffmpeg','link'], default='portaudio')

    parser.add_argument('--print',
                        help='specify amount of printing, 0: only hypos, 1: all recieved data, '
                             '2: all received data along with received timestamp (s), where start session timestamp = 0',
                        type=int, default=0)
    parser.add_argument('--list-available-languages', help='List available languages of mediator', action='store_true')
    parser.add_argument('--list-active-sessions', help='List active session on mediator', action='store_true')
    parser.add_argument("--output-file",
                        help="Path to the file to save the output translations", type=str, default=None)


    """
    PyAudio/Portaudio
    """
    parser.add_argument('-L', '--list', help='Pyaudio. List audio available audio devices', action='store_true')
    parser.add_argument('-a', '--audiodevice', help='Pyaudio. Index of audio device to use', default=-1, type=int)

    parser.add_argument('-ch', '--audiochannel', help='index of audio channel to use (first channel = 1)', type=int, default=None)

    """
    Ffmpeg
    """
    parser.add_argument('-f', '--ffmpeg-input', help='Input file/address that will be given to ffmpeg', type=str)
    parser.add_argument('--ffmpeg-pre', help='ffmpeg options inserted before input parameter (-f).'
            'Don\'t forget to escape via string so this will be one single parameter.'
            'The parameter will be delimited at whitespace and does not support escaping', type=str)
    parser.add_argument('--ffmpeg-post', help='ffmpeg options inserted after input parameter (-f).'
            'Don\'t forget to escape via string so this will be one single parameter.'
            'The parameter will be delimited at whitespace and does not support escaping', type=str)
    parser.add_argument(
            '--volume', help='Adjust the volume via ffmpeg', type=float, default=1.0)
    parser.add_argument('--ffmpeg-speed', help='set ffmpeg sending speed, -1 is infinite speed', type=float, default=1.0)

    parser.add_argument('--upload-video', help='Wether to upload the full ffmpeg input video', action='store_true')
    parser.add_argument('--translate_link', help='Wether to translate a link', action='store_true')
    parser.add_argument('--save-path', help="Where to store the session in the archiv", type=str, default="")

    """ Properties """
    parser.add_argument('--no-logging', help='Do not log the session on the server', action='store_true')
    parser.add_argument('--run-mt', help='Run a MT model in addition to ASR, comma separated string of output languages, e.g. "en-de,en-fr"', default=None)
    parser.add_argument('--asr-kv', action='append', type=lambda kv: kv.split('='), dest='asr_properties',
        help='Used asr properties, e.g. --asr-kv version=online --asr-kv segmenter=VAD --asr-kv stability_detection=False for online or --asr-kv version=offline --asr-kv segmenter=None for offline')
    # If the asr_server runs on a server not reachable from without our network, run e.g.
    # ssh -N -L 0.0.0.0:8001:i13hpc72:5052 i13hpc1.ira.uka.de
    # and use as asr_server
    # --asr-kv asr_server=http://YOUR_CURRENT_IP_ADDRESS:8001/asr/infer/None,None
    parser.add_argument('--no-textsegmenter', help='Set this to not use a textsegmenter', action='store_true')
    parser.add_argument('--textseg-kv', action='append', type=lambda kv: kv.split('='), dest='textseg_properties')

    parser.add_argument('--use-error-correction', action='store_true')

    parser.add_argument('--mt-kv', action='append', type=lambda kv: kv.split('='), dest='mt_properties',
            help='Used mt properties, e.g. --mt-kv mode=SendStable --mt-kv mt_server=http://URL:PORT/SOMETHING')

    parser.add_argument('--use-prep', help='Run a preprocessing model (e.g. noise filtering) before ASR', action='store_true')

    def parse_list(arg):
        return [int(x) for x in arg.split(',')]

    parser.add_argument('--shorten', type=parse_list, default=[], help='Comma-separated list of integers for shortening')

    parser.add_argument('--prep-kv', action='append', type=lambda kv: kv.split('='), dest='prep_properties',
            help='Used prep properties')

    parser.add_argument('--tts-kv', action='append', type=lambda kv: kv.split('='), dest='tts_properties',
            help='Used tts properties')
    parser.add_argument('--video-kv', action='append', type=lambda kv: kv.split('='), dest='video_properties',
            help='Used video properties')

    parser.add_argument('--show-on-website', help='Wether to show this session on the website', action='store_true')
    parser.add_argument('--website-title', help="Which title is shown on the website", type=str, default="Audioclient")
    parser.add_argument('--meta', help="Meta information for website title", type=str, default="")
    parser.add_argument('--access', help="Access information for website title", type=str, default="")

    parser.add_argument('--run-scheduler', help='Wether to run scheduler', action='store_true')
    parser.add_argument('--timeout', help="After how many seconds to stop the sending of audio, None: No timeout", type=int, default=None)

    parser.add_argument('--titanic-ip', default=None)

    parser.add_argument('--run-tts', help='Run a TTS model, comma separated string of output languages, e.g. "en,de"', default=None)
    parser.add_argument('--generate-video', help='Run a video generation model, comma separated string of output languages, e.g. "en,de"', default=None)
    parser.add_argument('--save-video', help='File to save the generated video locally on this pc to', default=None, type=str)

    parser.add_argument('--summarize', help='Adds a summarizer after text segmentation.', action='store_true')
    parser.add_argument('--speaker-diarization', help='TODO', action='store_true')

    parser.add_argument('--absolute-timestamps', help='Returns absolute timestamps', action='store_true')

    parser.add_argument('--memory-words', help='Words used in the memory-enhanced ASR model', nargs="+", default=None)

    parser.add_argument('--send-opus', help='Send opus audio instead of pcm_s16le', action='store_true')

    args = parser.parse_args()

    args.asr_properties = dict(args.asr_properties) if args.asr_properties is not None else {}
    args.mt_properties = dict(args.mt_properties) if args.mt_properties is not None else {}
    args.prep_properties = dict(args.prep_properties) if args.prep_properties is not None else {}
    args.textseg_properties = dict(args.textseg_properties) if args.textseg_properties is not None else {}
    args.tts_properties = dict(args.tts_properties) if args.tts_properties is not None else {}
    args.video_properties = dict(args.video_properties) if args.video_properties is not None else {}
    args.api = "ltapi"
    if args.token is not None:
        args.api = "webapi"

    return args


run_session()