extends Texture2DRD
# A picture that pictures.gd has sent to the card. It goes when nobody needs it any more
var card: RID


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and card.is_valid():
		texture_rd_rid = RID()
		RenderingServer.get_rendering_device().free_rid(card)
