import zipfile,struct,hashlib,json
from cryptography import x509
from cryptography.hazmat.primitives import hashes,serialization
from cryptography.hazmat.primitives.asymmetric import padding,ec
u=lambda a,i=0:struct.unpack_from('<I',a,i)[0]
q=lambda a,i=0:struct.unpack_from('<Q',a,i)[0]
def lp(a):
 n=u(a); assert n<=len(a)-4; return a[4:4+n],a[4+n:]
def seq(a):
 while a:
  v,a=lp(a); yield v
with zipfile.ZipFile('/mnt/data/ci146.zip') as z: a=z.read('build/app/outputs/flutter-apk/app-debug.apk')
e=a.rfind(b'PK\x05\x06'); assert e+22+struct.unpack_from('<H',a,e+20)[0]==len(a)
c=u(a,e+16); assert c+u(a,e+12)==e
s=q(a,c-24); b=c-s-8; assert q(a,b)==s and a[c-16:c]==b'APK Sig Block 42'
i=b+8; blocks={}
while i<c-24:
 n=q(a,i); t=u(a,i+8); assert n>=4 and i+8+n<=c-24 and t not in blocks; blocks[t]=a[i+12:i+8+n]; i+=8+n
assert i==c-24
signers,rest=lp(blocks[0x7109871a]); assert not rest
out=[]
for signer in seq(signers):
 sd,r=lp(signer); sigs,r=lp(r); pub,r=lp(r); assert not r
 ds,r=lp(sd); certs,r=lp(r); attrs,r=lp(r); assert r in (b"", b"\x00"*4), "unexpected signed trailing data"
 cert=x509.load_der_x509_certificate(next(seq(certs))); key=cert.public_key(); assert key.public_bytes(serialization.Encoding.DER,serialization.PublicFormat.SubjectPublicKeyInfo)==pub
 dig={u(v):lp(v[4:])[0] for v in seq(ds)}; sig={u(v):lp(v[4:])[0] for v in seq(sigs)}; assert list(dig)==list(sig)
 for alg,signature in sig.items():
  h=hashes.SHA512() if alg in (0x102,0x104,0x202) else hashes.SHA256(); hf=hashlib.sha512 if h.digest_size==64 else hashlib.sha256
  if alg in (0x101,0x102): key.verify(signature,sd,padding.PSS(mgf=padding.MGF1(h),salt_length=h.digest_size),h)
  elif alg in (0x103,0x104): key.verify(signature,sd,padding.PKCS1v15(),h)
  elif alg in (0x201,0x202): key.verify(signature,sd,ec.ECDSA(h))
  else: raise ValueError(hex(alg))
  tail=bytearray(a[e:]); struct.pack_into('<I',tail,16,b); chunks=[]
  for section in (memoryview(a)[:b],memoryview(a)[c:e],tail):
   for j in range(0,len(section),1048576):
    v=section[j:j+1048576]; hh=hf(b'\xa5'+struct.pack('<I',len(v))); hh.update(v); chunks.append(hh.digest())
  actual=hf(b'\x5a'+struct.pack('<I',len(chunks))+b''.join(chunks)).digest(); assert actual==dig[alg]
  out.append({'algorithm':hex(alg),'chunks':len(chunks),'content_digest':actual.hex(),'certificate_sha256':cert.fingerprint(hashes.SHA256()).hex(),'signature_verified':True})
assert out
assert all(v["certificate_sha256"] == "51c7fc93ef3d2a04bcd993e6e716b37949efdb74be9af7f48689cfc7ff5c3c53" for v in out)
print(json.dumps(out,indent=2))
