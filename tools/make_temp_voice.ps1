# 코드라이버 녹음 전까지 쓸 임시 음성을 Windows 음성 합성으로 만든다.
# 판매판에는 쓰지 말고 같은 파일 이름의 실제 녹음으로 바꾼다.
Add-Type -AssemblyName System.Speech
$out = Join-Path $PSScriptRoot '..\assets\voice\ko'
$lines = [ordered]@{
	left_1 = '왼쪽 완만하게'; left_2 = '왼쪽 코너'; left_3 = '왼쪽 급코너'; left_4 = '왼쪽 헤어핀'
	right_1 = '오른쪽 완만하게'; right_2 = '오른쪽 코너'; right_3 = '오른쪽 급코너'; right_4 = '오른쪽 헤어핀'
	salt = '소금 바닥'
}
$speaker = New-Object System.Speech.Synthesis.SpeechSynthesizer
$speaker.SelectVoiceByHints('NotSet', 'NotSet', 0, [Globalization.CultureInfo]'ko-KR')
$speaker.Rate = 4
$format = New-Object System.Speech.AudioFormat.SpeechAudioFormatInfo(22050, 'Sixteen', 'Mono')
foreach ($name in $lines.Keys) {
	$speaker.SetOutputToWaveFile((Join-Path $out "$name.wav"), $format)
	$speaker.Speak($lines[$name])
}
$speaker.Dispose()
