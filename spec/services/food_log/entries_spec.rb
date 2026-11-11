require "rails_helper"

RSpec.describe FoodLog::Entries do
  describe ".parse_date" do
    it "accepts a Date and an ISO 8601 date string" do
      expect(described_class.parse_date(Date.new(2026, 11, 11))).to eq(Date.new(2026, 11, 11))
      expect(described_class.parse_date("2026-11-11")).to eq(Date.new(2026, 11, 11))
    end

    it "gives nil for DateTime, Time, TimeWithZone, garbage and nil" do
      [ DateTime.now, Time.now, Time.zone.now, "nope", "2026-13-40", nil, 5, [] ].each do |bad|
        expect(described_class.parse_date(bad)).to be_nil
      end
    end
  end
end
