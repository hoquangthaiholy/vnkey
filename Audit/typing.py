"""Run from the project root after swift build. Only synthetic input is used."""
from subprocess import check_output

cases = []
for flag, vowels, tones in [
    ("", "a aw aa e ee i o oo ow u uw y", "sfrxj"),
    ("--vni", "a a8 a6 e e6 i o o6 o7 u u7 y", "12345"),
]:
    for raw, row in zip(vowels.split(), "áàảãạ ắằẳẵặ ấầẩẫậ éèẻẽẹ ếềểễệ íìỉĩị óòỏõọ ốồổỗộ ớờởỡợ úùủũụ ứừửữự ýỳỷỹỵ".split()):
        for tone, want in zip(tones, row):
            for upper in (False, True):
                cases.append((flag, (raw.upper() if upper else raw) + tone, want.upper() if upper else want))
for flag, pairs in {
    "": [("Tieengs Vieetj ", "Tiếng Việt "), ("ddwowngf ", "đường "), ("nguwowif ", "người "),
         ("quyeets ", "quyết "), ("nghieeng ", "nghiêng "), ("hoaf ", "hòa "), ("gif ", "gì "),
         ("tooi <s ", "tối "), ("ddaayy< ", "đây "), ("aas<<", ""), ("xin chaof!", "xin chào!"),
         ("user@example.com ", "user@example.com "), ("test_case ", "test_case "), ("123.45 ", "123.45 ")],
    "--vni": [("Tie6ng1 Vie6t5 ", "Tiếng Việt "), ("d9u7o7ng2 ", "đường "), ("2026 ", "2026 ")],
    "--modern": [("hoaf ", "hoà ")],
    "--tidy": [("xin ,", "xin,"), ("xin  ,", "xin  ,")],
    "--cap": [("xin. chaof ", "xin. Chào ")],
    "--smart": [(r"abc \<ngay ", "abc ngay "), (r"(\<ngay ", "(ngay "), (r"\hom<<< <ngay ", r"\ngay "),
                (r"abc \ho<<<ngay ", "abc ngay "), (r"C:\homnay ", r"C:\homnay ")],
}.items():
    cases.extend((flag, keys, want) for keys, want in pairs)

failed = 0
for flag, keys, want in cases:
    got = check_output([".build/debug/vnkey-tool", "type", keys, "--no-lexicon", *flag.split()], text=True).removesuffix("\n")
    if got != want:
        failed += 1
        print(flag, repr(keys), repr(got), "expected", repr(want))
print(len(cases), "cases,", failed, "differences")
