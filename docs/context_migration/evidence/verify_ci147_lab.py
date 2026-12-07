"""Exact CI147 narrow independent offline V2 validation; not Android UAT."""
import hashlib as h, struct as s, zipfile as z, io, json, sys
from cryptography import x509
from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import padding, rsa
HEAD='5e305b8567030b47c8c92d3aedb250071fbd4898'
ZIP='cdcdc2094dcdeb3a8946fe9d290c55b7e1d1d3e6d97c63b22be36917b03e4c0a'
APK='89c1f05bb7dd9cf0553a0724d26cc76e907d7fbe4415f97c3315d9245ff01b91'
PIN='51c7fc93ef3d2a04bcd993e6e716b37949efdb74be9af7f48689cfc7ff5c3c53'
def req(x,m):
    if not x: raise ValueError(m)
def u(b,p=0): return s.unpack_from('<I',b,p)[0]
def q(b,p=0): return s.unpack_from('<Q',b,p)[0]
def sha(b): return h.sha256(b).hexdigest()
def lp(b):
    req(len(b)>=4,'length'); n=u(b); req(n<=len(b)-4,'bounds'); return b[4:4+n],b[4+n:]
def one(b):
    v,t=lp(b); req(not t,'trailing'); return v
def v2(b,pin):
    e=b.rfind(b'PK\x05\x06',max(0,len(b)-65557)); req(e>=0 and e+22+s.unpack_from('<H',b,e+20)[0]==len(b),'EOCD')
    req(b[e+4:e+8]==bytes(4) and b[e+8:e+10]==b[e+10:e+12],'multidisk')
    cd=u(b,e+16); req(cd>=32 and cd+u(b,e+12)==e and b[cd-16:cd]==b'APK Sig Block 42','directory')
    size=q(b,cd-24); start=cd-size-8; req(start>=0 and q(b,start)==size,'block size')
    p=start+8; pairs={}
    while p<cd-24:
        n=q(b,p); req(n>=4 and p+8+n<=cd-24,'pair'); k=u(b,p+8); req(k not in pairs,'duplicate'); pairs[k]=b[p+12:p+8+n]; p+=8+n
    req(p==cd-24 and 0x7109871a in pairs,'v2 scheme')
    signer=one(one(pairs[0x7109871a])); signed,t=lp(signer); sigs,t=lp(t); pub=one(t)
    ds,t=lp(signed); certs,t=lp(t); attrs,t=lp(t); req(not attrs and t in (b'',bytes(4)),'attributes')
    cert=one(certs); req(sha(cert)==pin,'certificate pin')
    key=x509.load_der_x509_certificate(cert).public_key(); req(isinstance(key,rsa.RSAPublicKey) and key.public_bytes(serialization.Encoding.DER,serialization.PublicFormat.SubjectPublicKeyInfo)==pub,'key')
    def alg(b):
        a=one(b); req(u(a)==0x103,'algorithm'); return one(a[4:])
    key.verify(alg(sigs),signed,padding.PKCS1v15(),hashes.SHA256())
    end=bytearray(b[e:]); s.pack_into('<I',end,16,start); chunks=[]
    for sec in (memoryview(b)[:start],memoryview(b)[cd:e],end):
        for off in range(0,len(sec),1048576):
            c=sec[off:off+1048576]; hh=h.sha256(b'\xa5'+s.pack('<I',len(c))); hh.update(c); chunks.append(hh.digest())
    digest=h.sha256(b'\x5a'+s.pack('<I',len(chunks))+b''.join(chunks)).digest(); req(digest==alg(ds),'content digest mismatch')
    return dict(signer_sha256=sha(cert),algorithm='RSA_PKCS1_SHA256_0x103',chunks=len(chunks),content_digest=digest.hex())
def main(path):
    with open(path,'rb') as f: req(h.file_digest(f,'sha256').hexdigest()==ZIP,'ZIP SHA')
    with z.ZipFile(path) as f:
        req(f.testzip() is None and len(set(f.namelist()))==len(f.namelist())==7,'ZIP CRC/names')
        b=f.read('build/app/outputs/flutter-apk/app-debug.apk'); authority=dict(x.split('=',1) for x in f.read('issue13-cloud500-diag-authority.txt').decode().splitlines()); req(authority['DIAGNOSTIC_HEAD']==HEAD and sha(b)==APK==f.read('issue13-cloud500-diag.apk.sha256').decode().split()[0],'lineage')
    with z.ZipFile(io.BytesIO(b)) as f: req(f.testzip() is None and len(set(f.namelist()))==len(f.namelist()),'APK CRC/names')
    signer=v2(b,PIN); mutant=bytearray(b); mutant[100]^=1
    for candidate,pin,expected in ((bytes(mutant),PIN,'content digest mismatch'),(b,'0'*64,'certificate pin')):
        try: v2(candidate,pin)
        except ValueError as err: req(str(err)==expected,'wrong negative result')
        else: raise ValueError('negative accepted')
    return dict(head=HEAD,run=47729433356,artifact=16020889981,zip_sha256=ZIP,apk_sha256=APK,apk_bytes=len(b),zip_crc='PASS',apk_crc='PASS',v2=signer,negative_tamper='REJECTED',negative_wrong_pin='REJECTED',binary_manifest='NOT_RUN',official_local_apksigner='NOT_RUN',device='HOLD',production_activation=False)
if __name__=='__main__': print(json.dumps(main(sys.argv[1]),indent=2))
