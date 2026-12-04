extends RefCounted

static func select(title: String,mode: int,name: String,callback: Callable) -> Error:
	return DisplayServer.file_dialog_show(title,"",name,false,mode,PackedStringArray(["*.picklebackup ; Pickle backup"]),callback)

static func android_activity() -> Object:
	if OS.get_name()!="Android" or not Engine.has_singleton("AndroidRuntime"): return null
	return Engine.get_singleton("AndroidRuntime").getActivity()

static func retain_folder(folder: String) -> bool:
	var activity := android_activity()
	if activity==null: return DirAccess.dir_exists_absolute(folder)
	var uri: Variant=JavaClassWrapper.wrap("android.net.Uri").parse(folder)
	var resolver: Variant=activity.getContentResolver()
	resolver.takePersistableUriPermission(uri,3)
	var grants: Variant=resolver.getPersistedUriPermissions()
	for i: int in range(int(grants.size())):
		var permission: Variant=grants.get(i)
		if permission.isWritePermission() and str(permission.getUri().toString())==folder: return true
	return false

static func in_folder(folder: String,name: String) -> String:
	var activity := android_activity()
	if activity==null: return folder.path_join(name)
	var uri: Variant=JavaClassWrapper.wrap("android.net.Uri").parse(folder)
	var documents := JavaClassWrapper.wrap("android.provider.DocumentsContract")
	var parent: Variant=documents.buildDocumentUriUsingTree(uri,documents.getTreeDocumentId(uri))
	var result: Variant=documents.createDocument(activity.getContentResolver(),parent,"application/octet-stream",name)
	return str(result.toString()) if result!=null else ""

static func share(path: String) -> bool:
	var activity := android_activity()
	if activity==null or not path.begins_with("content://"): return false
	var uri: Variant=JavaClassWrapper.wrap("android.net.Uri").parse(path)
	var intents := JavaClassWrapper.wrap("android.content.Intent")
	var intent: Variant=intents.new("android.intent.action.SEND")
	intent.setType("application/octet-stream")
	intent.putExtra("android.intent.extra.STREAM",uri)
	intent.addFlags(1)
	activity.startActivity(intents.createChooser(intent,"Pickle backup"))
	return true
