class_name Progression
extends RefCounted

const CAMPAIGN: CampaignData = preload("res://data/campaign.tres")


static func is_unlocked(index: int) -> bool:
	if not CAMPAIGN.contains(index):
		return false
	return index == 0 or Profile.all_unlocked or is_completed(index) or is_completed(index - 1)


static func is_completed(index: int) -> bool:
	return CAMPAIGN.contains(index) and Profile.completed.has(CAMPAIGN.scenarios[index].id)


static func completed_count() -> int:
	var count := 0
	for scenario in CAMPAIGN.scenarios:
		if Profile.completed.has(scenario.id):
			count += 1
	return count
