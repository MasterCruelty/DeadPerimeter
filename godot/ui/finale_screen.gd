class_name FinaleScreen
## The vaccine finale as SortieBridge expects it: FinaleScreen.start(gs)
## returns the screen (a SortieScreen playing the three acts, see
## SortieScreen.start_vaccine) that emits finished(result) with
## finishVaccineCampaign's result + report (campaignReport) + party.


static func start(gs: Dictionary) -> Control:
	return SortieScreen.start_vaccine(gs, 3)
