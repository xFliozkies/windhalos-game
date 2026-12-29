extends Texture2DArrayRD
# Many pictures of one size, one behind the other, sent to the card one by one (to_card() in pictures.gd): in one piece they need a buffer as large as all of them together
var card: RID


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and card.is_valid():
		texture_rd_rid = RID()
		RenderingServer.get_rendering_device().free_rid(card)
