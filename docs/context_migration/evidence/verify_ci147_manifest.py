"""Narrow CI147 AXML verifier, adapted from verify_ci146_lab.py; no device authority."""
import hashlib, io, json, re, struct, sys, zipfile
HEAD='5e305b8567030b47c8c92d3aedb250071fbd4898'
ZIP='cdcdc2094dcdeb3a8946fe9d290c55b7e1d1d3e6d97c63b22be36917b03e4c0a'
APK='89c1f05bb7dd9cf0553a0724d26cc76e907d7fbe4415f97c3315d9245ff01b91'
PKG='com.easonliu.cloud500diag'
NS='http://schemas.android.com/apk/res/android'
PERMS={*('android.permission.'+x for x in ('ACCESS_NETWORK_STATE','FOREGROUND_SERVICE','FOREGROUND_SERVICE_DATA_SYNC','INTERNET','POST_NOTIFICATIONS','VIBRATE')),PKG+'.DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION'}
def require(ok, why):
    if not ok: raise ValueError(why)
def u16(b,p): return struct.unpack_from('<H',b,p)[0]
def u32(b,p): return struct.unpack_from('<I',b,p)[0]
def parse_manifest(b):
    require(len(b)>=8 and u16(b,0)==3 and u16(b,2)==8 and u32(b,4)==len(b),'AXML root')
    strings=None; nodes=[]; stack=[]; p=8
    def val(i):
        if i==0xffffffff:return None
        require(strings is not None and i<len(strings),'string index'); return strings[i]
    while p<len(b):
        require(p+8<=len(b),'chunk header')
        kind,hs,n=struct.unpack_from('<HHI',b,p)
        require(hs>=8 and n>=hs and p+n<=len(b),'chunk bounds')
        if kind==1:
            require(strings is None and hs>=28,'string pool')
            count,styles,flags,base,stylebase=struct.unpack_from('<IIIII',b,p+8)
            require(count<=100000 and hs+4*(count+styles)<=base<=n,'string offsets')
            limit=p+(stylebase or n); require(p+base<=limit<=p+n,'pool end'); strings=[]
            def l8(q):
                require(q<limit,'length'); k=b[q]; q+=1
                if k&128:
                    require(q<limit,'length2'); k=((k&127)<<8)|b[q]; q+=1
                return k,q
            def l16(q):
                require(q+2<=limit,'length16'); k=u16(b,q); q+=2
                if k&32768:
                    require(q+2<=limit,'length32'); k=((k&32767)<<16)|u16(b,q); q+=2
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
            require(offset>=20 and asz==20 and ext+offset+asz*count<=p+n,'attributes'); attrs={}
            for i in range(count):
                q=ext+offset+asz*i; ns,key,raw=struct.unpack_from('<III',b,q); ts,zero,typ,data=struct.unpack_from('<HBBI',b,q+12)
                require(ts==8 and zero==0,'typed value'); k=(val(ns),val(key)); require(k not in attrs,'duplicate attribute')
                attrs[k]=val(data) if typ==3 else bool(data) if typ==18 else data if typ in (16,17) else {'type':typ,'data':data}
                if raw!=0xffffffff and typ==3: require(val(raw)==attrs[k],'raw mismatch')
            nodes.append((tuple(stack),name,attrs)); stack.append(name)
        elif kind==0x103:
            require(hs==16 and n>=24 and stack and stack[-1]==val(u32(b,p+hs+4)),'end element'); stack.pop()
        else: require(kind in (0x100,0x101,0x180,0x104),'unknown chunk')
        p+=n
    require(not stack and nodes and nodes[0][1]=='manifest' and sum(1 for path,_,_ in nodes if not path)==1,'root elements')
    root=nodes[0][2]; a=lambda attrs,k: attrs.get((NS,k))
    return dict(package=root.get((None,'package')),version_code=a(root,'versionCode'),version_name=a(root,'versionName'),permissions=sorted(a(attrs,'name') for path,tag,attrs in nodes if path==('manifest',) and tag in ('uses-permission','uses-permission-sdk-23')),sdk=[{k:a(attrs,k) for k in ('minSdkVersion','targetSdkVersion')} for path,tag,attrs in nodes if tag=='uses-sdk' and path==('manifest',)],services=[{k:a(attrs,k) for k in ('name','process','exported')} for path,tag,attrs in nodes if tag=='service' and path==('manifest','application')],required_hardware=[a(attrs,'name') for path,tag,attrs in nodes if tag=='uses-feature' and path==('manifest',) and a(attrs,'required') is not False])
def validate_identity(d,declared):
    require((d['package'],d['version_code'],d['version_name'])==(PKG,900147,'0.4.147'),'package/version')
    require(d['sdk']==[{'minSdkVersion':24,'targetSdkVersion':36}],'sdk')
    require(len(d['permissions'])==len(PERMS) and set(d['permissions'])==PERMS==set(declared),'permission allowlist')
    require(not d['required_hardware'],'required hardware')
    probe=[s for s in d['services'] if (s['name'] or '').endswith('.PlatformPdfProbeService')]
    require(len(probe)==1 and probe[0]['process']==':platform_pdf_probe' and probe[0]['exported'] is False,'probe isolation')
    return d
def main(path):
    with open(path,'rb') as f: require(hashlib.file_digest(f,'sha256').hexdigest()==ZIP,'ZIP SHA')
    with zipfile.ZipFile(path) as z:
        auth=dict(x.split('=',1) for x in z.read('issue13-cloud500-diag-authority.txt').decode().splitlines())
        require(auth['DIAGNOSTIC_HEAD']==HEAD,'HEAD'); b=z.read('build/app/outputs/flutter-apk/app-debug.apk')
        require(hashlib.sha256(b).hexdigest()==APK==z.read('issue13-cloud500-diag.apk.sha256').decode().split()[0],'APK SHA')
        declared=re.findall(r"^uses-permission: name='([^']+)'",z.read('issue13-cloud500-diag-permissions.txt').decode(),re.M)
    with zipfile.ZipFile(io.BytesIO(b)) as apk: d=validate_identity(parse_manifest(apk.read('AndroidManifest.xml')),declared)
    return dict(head=HEAD,run=47729433356,artifact=16020889981,zip_sha256=ZIP,apk_sha256=APK,manifest=d,permission_aapt_parity='PASS',scope='STATIC_ONLY',device='HOLD',production_activation=False)
if __name__=='__main__': print(json.dumps(main(sys.argv[1]),indent=2))
