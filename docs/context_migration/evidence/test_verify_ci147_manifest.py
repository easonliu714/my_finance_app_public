import copy, unittest
from verify_ci147_manifest import PKG, PERMS, parse_manifest, validate_identity
class IdentityTests(unittest.TestCase):
    def setUp(self):
        self.d=dict(package=PKG,version_code=900147,version_name='0.4.147',permissions=sorted(PERMS),sdk=[dict(minSdkVersion=24,targetSdkVersion=36)],services=[dict(name='me.movenext.flutter_pdf_text.PlatformPdfProbeService',process=':platform_pdf_probe',exported=False)],required_hardware=[])
    def test_positive(self): self.assertEqual(validate_identity(self.d,PERMS),self.d)
    def test_wrong_package_and_version(self):
        for k,v in [('package','wrong'),('version_code',900146),('version_name','0.4.146')]:
            with self.subTest(k=k), self.assertRaisesRegex(ValueError,'package/version'): validate_identity(dict(self.d,**{k:v}),PERMS)
    def test_extra_permission(self):
        with self.assertRaisesRegex(ValueError,'allowlist'): validate_identity(dict(self.d,permissions=self.d['permissions']+['android.permission.CAMERA']),PERMS)
    def test_exported_probe(self):
        d=copy.deepcopy(self.d); d['services'][0]['exported']=True
        with self.assertRaisesRegex(ValueError,'isolation'): validate_identity(d,PERMS)
    def test_malformed_axml(self):
        with self.assertRaisesRegex(ValueError,'AXML root'): parse_manifest(b'bad')
    def test_aapt_mismatch(self):
        with self.assertRaisesRegex(ValueError,'allowlist'): validate_identity(self.d,[])
    def test_sdk_and_hardware(self):
        with self.assertRaisesRegex(ValueError,'sdk'): validate_identity(dict(self.d,sdk=[]),PERMS)
        with self.assertRaisesRegex(ValueError,'hardware'): validate_identity(dict(self.d,required_hardware=['android.hardware.camera']),PERMS)
if __name__=='__main__': unittest.main()
