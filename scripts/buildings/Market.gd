extends Building
class_name Market
## Tržiště — NÁVRH: 175 D, 60 s, 2100 HP, 80×80, věk 3. AoE II–like commodity trade.


func _ready() -> void:
	building_id = "market"
	display_name = "Tržiště"
	footprint = Vector2(80, 80)
	max_hp = 2100.0
	build_time = 60.0
	super._ready()
	add_to_group("markets")


## Buy 100 of food/wood/stone for current team gold price.
func trade_buy(resource: String) -> bool:
	if not is_complete or team != 0:
		return false
	if resource not in GameManager.MARKET_RESOURCES:
		return false
	if not GameManager.can_market_buy(team, resource):
		NotificationManager.show_message("Nedostatek zlata na nákup.")
		return false
	var price := GameManager.get_market_price(team, resource)
	if not GameManager.market_buy(team, resource):
		return false
	NotificationManager.show_message(
		"Nákup: −%d Zlato / +%d %s" % [price, GameManager.MARKET_LOT, _res_cz(resource)]
	)
	return true


## Sell 100 of food/wood/stone for 70% of listed price (30% fee).
func trade_sell(resource: String) -> bool:
	if not is_complete or team != 0:
		return false
	if resource not in GameManager.MARKET_RESOURCES:
		return false
	if not GameManager.can_market_sell(team, resource):
		NotificationManager.show_message("Nedostatek (%s) na prodej." % _res_cz(resource))
		return false
	var price := GameManager.get_market_price(team, resource)
	var gain := GameManager.market_sell_gold(price)
	if not GameManager.market_sell(team, resource):
		return false
	NotificationManager.show_message(
		"Prodej: −%d %s / +%d Zlato" % [GameManager.MARKET_LOT, _res_cz(resource), gain]
	)
	return true


## Compat: sell wood→gold (100-lot).
func trade_wood_for_gold(wood_amount: int = 100) -> bool:
	if wood_amount != GameManager.MARKET_LOT:
		NotificationManager.show_message("Obchod jen po 100.")
		return false
	return trade_sell("wood")


func _res_cz(resource: String) -> String:
	match resource:
		"food":
			return "Jídlo"
		"wood":
			return "Dřevo"
		"stone":
			return "Kámen"
		_:
			return resource
