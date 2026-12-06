"""Narrow offline verifier for the exact CI146 Lab artifact, not apksigner.
Python cryptography required. Never grants production or device acceptance.
"""
import hashlib, json, struct, sys, zipfile, io, re
from cryptography import x509
from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import padding, rsa
from cryptography.exceptions import InvalidSignature

HEAD='da0f4e6e626dba799cd42933dcbf0cdfb5f3d639'
ZIP_SHA='5047a83e67bf62f43f9695d2010eadd529e10267aa613c8c167502c7e42ad6b9'
APK_SHA='e9060008e31e97e69ce6b2c3a60ab05a02d958734542f2f4923b391c19b26521'
PIN='51c7fc93ef3d2a04bcd993e6e716b37949efdb74be9af7f48689cfc7ff5c3c53'
PKG='com.easonliu.cloud500diag'
NS='http://schemas.android.com/apk/res/android'

def require(ok, why):
    if not ok: raise ValueError(why)
def u16(b,p): return struct.unpack_from('<H',b,p)[0]
def u32(b,p): return struct.unpack_from('<I',b,p)[0]
def u64(b,p): return struct.unpack_from('<Q',b,p)[0]
def sha(b): return hashlib.sha256(b).hexdigest()
def lp(b):
    require(len(b)>=4,'truncated length'); n=u32(b,0)
    require(n<=len(b)-4,'truncated value'); return b[4:4+n],b[4+n:]
def records(b):
    out=[]
    while b:
        v,b=lp(b); out.append(v)
    return out

def verify_v2(b):
    e=b.rfind(b'PK\x05\x06',max(0,len(b)-65557))
    require(e>=0 and e+22+u16(b,e+20)==len(b),'EOCD')
    require(u16(b,e+4)==u16(b,e+6)==0 and u16(b,e+8)==u16(b,e+10),'multidisk')
    cd=u32(b,e+16); require(cd+u32(b,e+12)==e and cd>=32,'central directory')
    require(b[cd-16:cd]==b'APK Sig Block 42','signing magic')
    size=u64(b,cd-24); start=cd-size-8
    require(start>=0 and u64(b,start)==size,'signing size')
    p=start+8; schemes={}
    while p<cd-24:
        n=u64(b,p); require(n>=4 and p+8+n<=cd-24,'pair size')
        ident=u32(b,p+8); require(ident not in schemes,'duplicate pair')
        schemes[ident]=b[p+12:p+8+n]; p+=8+n
    require(p==cd-24 and 0x7109871a in schemes,'v2 block')
    seq,tail=lp(schemes[0x7109871a]); require(not tail,'v2 trailing')
    signers=records(seq); require(len(signers)==1,'single signer')
    signed,rest=lp(signers[0]); sigs,rest=lp(rest); pub,rest=lp(rest)
    require(not rest,'signer trailing')
    ds,rest=lp(signed); certs,rest=lp(rest); attrs,rest=lp(rest)
    require(rest in (b'',b'\0'*4),'signed trailing data')
    # Exact observed padding is authenticated, not stripped before verification.
    require(not attrs,'unexpected attributes')
    cert_list=records(certs); require(len(cert_list)==1,'certificate count')
    cert=cert_list[0]; require(sha(cert)==PIN,'certificate pin')
    key=x509.load_der_x509_certificate(cert).public_key()
    require(isinstance(key,rsa.RSAPublicKey),'RSA key')
    require(key.public_bytes(serialization.Encoding.DER,serialization.PublicFormat.SubjectPublicKeyInfo)==pub,'public key mismatch')
    def single_alg(raw):
        rs=records(raw); require(len(rs)==1 and u32(rs[0],0)==0x103,'algorithm')
        val,tail=lp(rs[0][4:]); require(not tail,'algorithm trailing'); return val
    digest=single_alg(ds); sig=single_alg(sigs)
    key.verify(sig,signed,padding.PKCS1v15(),hashes.SHA256())
    eocd=bytearray(b[e:]); struct.pack_into('<I',eocd,16,start)
    digests=[]
    for section in (memoryview(b)[:start],memoryview(b)[cd:e],eocd):
        for off in range(0,len(section),1048576):
            chunk=section[off:off+1048576]
            h=hashlib.sha256(b'\xa5'+struct.pack('<I',len(chunk))); h.update(chunk); digests.append(h.digest())
    actual=hashlib.sha256(b'\x5a'+struct.pack('<I',len(digests))+b''.join(digests)).digest()
    require(actual==digest,'content digest mismatch')
    return {'algorithm':'RSA_PKCS1_SHA256_0x103','signer_sha256':sha(cert),'chunks':len(digests),'content_digest_sha256':actual.hex(),'signed_trailing_hex':rest.hex(),'signed_data_sha256':sha(signed),'signature_verified':True,'signing_block_start':start}

def manifest(b):
    require(u16(b,0)==3 and u16(b,2)==8 and u32(b,4)==len(b),'AXML root')
    strings=None; nodes=[]; stack=[]; p=8
    def val(i):
        if i==0xffffffff:return None
        require(strings is not None and i<len(strings),'string index'); return strings[i]
    while p<len(b):
        kind,hs,n=struct.unpack_from('<HHI',b,p)
        require(hs>=8 and n>=hs and p+n<=len(b),'AXML chunk bounds')
        if kind==1:
            require(strings is None and hs>=28,'string pool')
            count,styles,flags,base,stylebase=struct.unpack_from('<IIIII',b,p+8)
            require(count<=100000 and hs+4*(count+styles)<=base<=n,'string offsets')
            limit=p+(stylebase or n); require(p+base<=limit<=p+n,'string pool end')
            strings=[]
            def l8(q):
                require(q<limit,'string length'); k=b[q]; q+=1
                if k&128:
                    require(q<limit,'string length2'); k=((k&127)<<8)|b[q]; q+=1
                return k,q
            def l16(q):
                require(q+2<=limit,'string length16'); k=u16(b,q); q+=2
                if k&32768:
                    require(q+2<=limit,'string length32'); k=((k&32767)<<16)|u16(b,q); q+=2
                return k,q
            for i in range(count):
                q=p+base+u32(b,p+hs+4*i); require(q<limit,'string position')
                if flags&256:
                    _,q=l8(q); k,q=l8(q); require(q+k<limit and b[q+k]==0,'utf8 terminator'); strings.append(b[q:q+k].decode('utf-8'))
                else:
                    k,q=l16(q); k*=2; require(q+k+2<=limit and b[q+k:q+k+2]==b'\0\0','utf16 terminator'); strings.append(b[q:q+k].decode('utf-16le'))
        elif kind==0x102:
            require(hs==16 and n>=36,'start element'); ext=p+hs
            name=val(u32(b,ext+4)); offset,asz,count=struct.unpack_from('<HHH',b,ext+8)
            require(offset>=20 and asz==20 and ext+offset+asz*count<=p+n,'attributes')
            attrs={}
            for i in range(count):
                q=ext+offset+asz*i; ns,key,raw=struct.unpack_from('<III',b,q)
                ts,zero,typ,data=struct.unpack_from('<HBBI',b,q+12)
                require(ts==8 and zero==0,'typed value')
                k=(val(ns),val(key)); require(k not in attrs,'duplicate attribute')
                attrs[k]=val(data) if typ==3 else bool(data) if typ==18 else data if typ in (16,17) else {'type':typ,'data':data}
                if raw!=0xffffffff and typ==3: require(val(raw)==attrs[k],'raw mismatch')
            nodes.append((tuple(stack),name,attrs)); stack.append(name)
        elif kind==0x103:
            require(hs==16 and n>=24 and stack and stack[-1]==val(u32(b,p+hs+4)),'end element'); stack.pop()
        elif kind not in (0x100,0x101,0x180,0x104): raise ValueError('unknown AXML chunk')
        p+=n
    require(not stack and nodes and nodes[0][1]=='manifest' and sum(1 for path,tag,_ in nodes if not path)==1,'root elements')
    root=nodes[0][2]; a=lambda attrs,k: attrs.get((NS,k))
    result={'package':root.get((None,'package')),'version_code':a(root,'versionCode'),'version_name':a(root,'versionName')}
    permissions=sorted(a(attrs,'name') for path,tag,attrs in nodes if path==('manifest',) and tag in ('uses-permission','uses-permission-sdk-23'))
    result['permissions']=permissions
    result['sdk']=[{k:a(attrs,k) for k in ('minSdkVersion','targetSdkVersion')} for path,tag,attrs in nodes if tag=='uses-sdk' and path==('manifest',)]
    result['services']=[{k:a(attrs,k) for k in ('name','process','exported','foregroundServiceType')} for path,tag,attrs in nodes if tag=='service' and path==('manifest','application')]
    result['required_hardware']=[a(attrs,'name') for path,tag,attrs in nodes if tag=='uses-feature' and path==('manifest',) and a(attrs,'required') is not False]
    require(result['package']==PKG and result['version_code']==900146 and result['version_name']=='0.4.146','package/version')
    required={'android.permission.INTERNET','android.permission.FOREGROUND_SERVICE','android.permission.FOREGROUND_SERVICE_DATA_SYNC'}
    forbidden={'android.permission.CAMERA','android.permission.RECORD_AUDIO','android.permission.READ_EXTERNAL_STORAGE','android.permission.WRITE_EXTERNAL_STORAGE'}
    require(required<=set(permissions) and not forbidden.intersection(permissions),'permission policy')
    require(not any(x.startswith('android.hardware.camera') or x=='android.hardware.microphone' for x in result['required_hardware'] if isinstance(x,str)),'hardware policy')
    probe=[s for s in result['services'] if s['name'].endswith('.PlatformPdfProbeService')]
    require(len(probe)==1 and probe[0]['process']==':platform_pdf_probe' and probe[0]['exported'] is False,'probe isolation')
    return result

def main(path):
    with open(path,'rb') as f: zhash=hashlib.file_digest(f,'sha256').hexdigest()
    require(zhash==ZIP_SHA,'artifact zip digest')
    with zipfile.ZipFile(path) as z:
        require(z.testzip() is None,'artifact CRC')
        require(len(z.namelist())==len(set(z.namelist())),'duplicate ZIP names')
        b=z.read('build/app/outputs/flutter-apk/app-debug.apk')
        authority=dict(line.split('=',1) for line in z.read('issue13-cloud500-diag-authority.txt').decode().splitlines())
        require(authority['DIAGNOSTIC_HEAD']==HEAD,'artifact HEAD')
        require(sha(b)==APK_SHA==z.read('issue13-cloud500-diag.apk.sha256').decode().split()[0],'APK SHA')
        declared=set(re.findall(r"^uses-permission: name='([^']+)'",z.read('issue13-cloud500-diag-permissions.txt').decode(),re.M))
    with zipfile.ZipFile(io.BytesIO(b)) as apk:
        require(apk.testzip() is None,'APK CRC'); require(len(apk.namelist())==len(set(apk.namelist())),'duplicate APK names')
        identity=manifest(apk.read('AndroidManifest.xml'))
    require(set(identity['permissions'])==declared,'aapt permission mismatch')
    signer=verify_v2(b)
    # Change one authenticated byte in memory; the original APK is untouched.
    mutant=bytearray(b); mutant[100]^=1
    try: verify_v2(bytes(mutant))
    except ValueError as exc: require(str(exc)=='content digest mismatch','unexpected mutation error')
    else: raise ValueError('tampered APK accepted')
    del mutant
    # Change the expected certificate pin, not the file.
    global PIN
    original=PIN; PIN='0'*64
    try:
        try: verify_v2(b)
        except ValueError as exc: require(str(exc)=='certificate pin','unexpected pin failure')
        else: raise ValueError('wrong pin accepted')
    finally: PIN=original
    return {'head':HEAD,'ci_run':47616371048,'artifact_id':15974130709,'zip_sha256':zhash,'zip_crc':'PASS','apk_sha256':sha(b),'apk_crc':'PASS','apk_bytes':len(b),'manifest':identity,'v2':signer,'negative_content_tamper':'REJECTED','negative_wrong_pin':'REJECTED','official_local_apksigner':'NOT_RUN','device_upgrade':'HOLD','actual_android_pdf':'HOLD','production_activation':False}
if __name__=='__main__': print(json.dumps(main(sys.argv[1]),ensure_ascii=False,indent=2))
