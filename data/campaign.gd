class_name CampaignData
extends Resource

@export var scenarios: Array[ScenarioData]


func contains(index: int) -> bool:
	return index >= 0 and index < scenarios.size()
