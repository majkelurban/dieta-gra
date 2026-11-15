# Nightly: rebuilds today's anonymous aggregates for every public plan.
class CreatorPlanStatsJob < ApplicationJob
  queue_as :default

  def perform
    CreatorPlan.public_plans.find_each { Studio::PlanStats::Build.call(plan: _1, day: Date.current) }
  end
end
