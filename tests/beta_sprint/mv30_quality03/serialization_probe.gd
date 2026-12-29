extends SceneTree
## Metadata diagnostic only, no gameplay/progress authority.
func _initialize() -> void:
	var before={"settings":{"game_feel":{"version":1,"hint_strength":1,"contrast":true}}}
	var after: Dictionary=JSON.parse_string(JSON.stringify(before))
	print(JSON.stringify({"kind":"METADATA_DIAGNOSTIC_ONLY","dictionary_equal":before==after,"version_types":[typeof(before.settings.game_feel.version),typeof(after.settings.game_feel.version)],"roundtrip_text_equal":JSON.stringify(before)==JSON.stringify(after)}))
	quit()
