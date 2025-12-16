import requests
import json

token = '6muzbP3P-PAm8Zlg8cG0-4H3M-AfFLFvatzmNsr8Wdk=|1766330179|ulksl@student.kit.edu'
cookie = {
        '_forward_auth': token
    }
header = {
        'Content-Type': 'application/json; charset=utf-f',
    }
body = {
    "bot": "bot",
    "tts": "\"TRUE\""
}

res = requests.post(
    'https://lt2srv.iar.kit.edu/webapi/start_dialog',
    headers=header,
    cookies=cookie,
    data=json.dumps(body)
)

ids = res.text.split(" ")

print("Session ID: " + ids[0])
print("Stream ID: " + ids[1])