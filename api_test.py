import requests
import json


print("Requesting new session id")

token = '6muzbP3P-PAm8Zlg8cG0-4H3M-AfFLFvatzmNsr8Wdk=|1766330179|ulksl@student.kit.edu'
url = 'https://lt2srv.iar.kit.edu/'
api = 'webapi'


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
print("Setting graph")
g = {}
g["user:"+streamID] = ["log", "asr:0"]
g["asr:0"] = ["log", "api"]
res = requests.post(url + "/"+api+"/" + sessionID + "/setgraph", json=json.dumps(g), cookies={'_forward_auth': token});

try:
    start_time = time.time()
    send_start(url, sessionID, streamID, false, save_path, website_title, meta, access, api, token)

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


if res.status_code != 200:
    print(res.status_code,res.text)
    print("ERROR in setting graph")
    sys.exit(1)




