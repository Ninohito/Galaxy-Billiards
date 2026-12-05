class_name Localization
extends RefCounted
## 表示する言語(英語 / 日本語)の切り替え。GameSettings.language を反映する(GameSettings.apply_engine から呼ぶ)。
## 訳は assets/i18n/ja.po(msgid は英語の表記そのもの)。Label・Button の文字は Godot が自動で訳す(text が msgid と一致するとき)。
## 書式つきの文字(数値を入れるもの)は、スクリプトで tr("... %d ...") % 値 のように書式を先に訳す。
## 日本語のときは見出し(HeadingLabel / HeadingButton)も DotGothic16 にする(Silkscreen は英字だけのため)。

const LANGUAGES: Array[String] = ["en", "ja"]
## 設定画面の選択肢(訳さない。それぞれの言語で書く)。
const NAMES: Array[String] = ["ENGLISH", "日本語"]

const BODY_FONT: FontFile = preload("res://assets/fonts/DotGothic16-Regular.ttf")
const HEADING_FONT: FontFile = preload("res://assets/fonts/Silkscreen-Bold.ttf")
const HEADING_TYPES: Array[StringName] = [&"HeadingLabel", &"HeadingButton"]


static func apply(language: String) -> void:
	var lang: String = language if language in LANGUAGES else "en"
	TranslationServer.set_locale(lang)
	var theme: Theme = ThemeDB.get_project_theme()
	if theme == null:
		return
	var font: Font = BODY_FONT if lang == "ja" else HEADING_FONT
	for type in HEADING_TYPES:
		if theme.get_font(&"font", type) != font:
			theme.set_font(&"font", type, font)


static func index_of(language: String) -> int:
	return maxi(LANGUAGES.find(language), 0)
