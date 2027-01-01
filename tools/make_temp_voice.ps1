# 코드라이버 녹음 전까지 쓸 임시 음성을 Windows 음성 합성으로 만든다.
# 판매판에는 쓰지 말고 같은 파일 이름의 실제 녹음으로 바꾼다.
# 이름을 주면 그것만 만든다.
param([string[]]$Only)
Add-Type -AssemblyName System.Speech
$lines = @{
	ko = [ordered]@{
		left_1 = '왼쪽 완만하게'; left_2 = '왼쪽 코너'; left_3 = '왼쪽 급코너'; left_4 = '왼쪽 헤어핀'
		right_1 = '오른쪽 완만하게'; right_2 = '오른쪽 코너'; right_3 = '오른쪽 급코너'; right_4 = '오른쪽 헤어핀'
		salt = '소금 바닥'; mud = '진흙'; gravel = '자갈길'; ice = '빙판'
	}
	en = [ordered]@{
		left_1 = 'easy left'; left_2 = 'medium left'; left_3 = 'hard left'; left_4 = 'hairpin left'
		right_1 = 'easy right'; right_2 = 'medium right'; right_3 = 'hard right'; right_4 = 'hairpin right'
		salt = 'salt flats'; mud = 'mud'; gravel = 'gravel'; ice = 'ice'
	}
}
$cultures = @{ ko = 'ko-KR'; en = 'en-US' }
$format = New-Object System.Speech.AudioFormat.SpeechAudioFormatInfo(22050, 'Sixteen', 'Mono')
foreach ($language in $lines.Keys) {
	$out = Join-Path $PSScriptRoot "..\assets\voice\$language"
	New-Item -ItemType Directory -Force $out | Out-Null
	$speaker = New-Object System.Speech.Synthesis.SpeechSynthesizer
	$speaker.SelectVoiceByHints('NotSet', 'NotSet', 0, [Globalization.CultureInfo]$cultures[$language])
	$speaker.Rate = 4
	foreach ($name in $lines[$language].Keys) {
		if ($Only -and $name -notin $Only) { continue }
		$speaker.SetOutputToWaveFile((Join-Path $out "$name.wav"), $format)
		$speaker.Speak($lines[$language][$name])
	}
	$speaker.Dispose()
}
