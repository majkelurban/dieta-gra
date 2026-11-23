require "rails_helper"

RSpec.describe Game::Level do
  it "follows 100*(n-1)^2 and stops at 50" do
    expect(described_class.for_xp(0)).to eq(1)
    expect(described_class.for_xp(99)).to eq(1)
    expect(described_class.for_xp(100)).to eq(2)
    expect(described_class.for_xp(399)).to eq(2)
    expect(described_class.for_xp(400)).to eq(3)
    expect(described_class.for_xp(10_000_000)).to eq(50)
  end

  it "reports progress inside a level" do
    expect(described_class.progress(150)).to include(level: 2, into: 50, needed: 300, percent: 16, max: false)
    expect(described_class.progress(10_000_000)).to include(level: 50, max: true, percent: 100)
  end

  it "has a title for every level" do
    titles = I18n.t("game.titles")
    expect(described_class.title_index(described_class::MAX)).to be < titles.size
  end
end
