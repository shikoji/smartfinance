"""Executar somente com o emulador local do Firestore."""
import base64
import json
import time
from urllib.request import Request, urlopen
from urllib.error import HTTPError

url = 'http://127.0.0.1:8787/v1/projects/demo-smart/databases/(default)/documents/users/a'
def encoded(obj):
    return base64.urlsafe_b64encode(json.dumps(obj).encode()).decode().rstrip('=')

def check(uid, path, write, expected):
    now = int(time.time())
    headers = {'Content-Type':'application/json'}
    if uid:
        claims = dict(sub=uid, user_id=uid, aud='demo-smart', iat=now, exp=now+3600,
                      iss='https://securetoken.google.com/demo-smart', firebase={'sign_in_provider':'password'})
        headers['Authorization'] = 'Bearer '+encoded({'alg':'none'})+'.'+encoded(claims)+'.'
    data = b'{"fields":{"id":{"stringValue":"sample"}}}' if write else None
    try:
        with urlopen(Request(url+path, data, headers, method='PATCH' if write else 'GET')) as response:
            status=response.status
    except HTTPError as error:
        status=error.code
    assert status==expected, (uid,path,write,status,expected)
    print(uid,path,write,status)

p='/finance_v2/sample'
check('a',p,True,200)
check('a',p,False,200)
check('a','',True,403)
check('a','/finance_v2/wrong',True,403)
for outsider in ['b',None]:
    check(outsider,p,False,403)
    check(outsider,p,True,403)
    check(outsider,'',False,403)
    check(outsider,'/finance_v2',False,403)
