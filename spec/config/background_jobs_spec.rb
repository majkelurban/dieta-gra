require "rails_helper"

# Production must have a real queue and cache, otherwise the nightly plan statistics never run.
RSpec.describe "Background jobs configuration" do
  it "runs the plan statistics job nightly through Solid Queue" do
    recurring = YAML.load_file(Rails.root.join("config/recurring.yml"))["production"]
    expect(recurring["creator_plan_stats"]).to include("class" => "CreatorPlanStatsJob")
    expect(Object.const_get(recurring["creator_plan_stats"]["class"])).to be < ApplicationJob
  end

  it "uses Solid Queue and Solid Cache in production" do
    prod = File.read(Rails.root.join("config/environments/production.rb"))
    expect(prod).to match(/^\s*config\.active_job\.queue_adapter = :solid_queue/)
    expect(prod).to match(/^\s*config\.cache_store = :solid_cache_store/)
    expect(Rails.root.join("db/queue_schema.rb")).to exist
    expect(Rails.root.join("db/cache_schema.rb")).to exist
    expect(YAML.load_file(Rails.root.join("config/queue.yml"), aliases: true)["production"]["workers"]).to be_present
    expect(File.read(Rails.root.join("Dockerfile"))).to include('SOLID_QUEUE_IN_PUMA="1"')
    expect(File.read(Rails.root.join("config/puma.rb"))).to include("plugin :solid_queue")
  end
end
