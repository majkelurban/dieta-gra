require "rails_helper"

RSpec.describe "Exercises" do
  let(:user) { create_user }
  let(:other) { create_user(email_address: "b@example.com") }

  before { Exercises::SeedGlobal.call }

  describe Exercises::SeedGlobal do
    it "creates 40 global exercises and is idempotent" do
      expect(Exercise.global.count).to eq(40)
      expect { described_class.call }.not_to change(Exercise, :count)
    end

    it "has a Polish and English name for every slug and valid enums" do
      Exercise.global.find_each do |e|
        %i[pl en].each { |l| expect(I18n.t("exercises.names.#{e.slug}", locale: l, default: nil)).to be_present, "#{l} #{e.slug}" }
        expect(Exercise::MUSCLE_GROUPS).to include(e.muscle_group)
      end
    end
  end

  describe Exercises::Create do
    it "creates a private exercise" do
      r = described_class.call(user:, name: "  Cable   crossover ", muscle_group: "chest", kind: "reps", equipment: "Cable")
      expect(r).to be_success
      expect(r.exercise.owner_user).to eq(user)
      expect(r.exercise.name).to eq("Cable crossover")
    end

    it "ignores ownership and slug from params" do
      r = described_class.call(user:, name: "X", muscle_group: "core", owner_user_id: other.id, slug: "bench_press")
      expect(r.exercise.owner_user).to eq(user)
      expect(r.exercise.slug).to be_nil
    end

    it "fails on a duplicate (case-insensitive), a bad group, a bad kind and a missing user" do
      described_class.call(user:, name: "Fly", muscle_group: "chest")
      expect(described_class.call(user:, name: "fly", muscle_group: "chest")).not_to be_success
      expect(described_class.call(user:, name: "A", muscle_group: "feet")).not_to be_success
      expect(described_class.call(user:, name: "B", muscle_group: "core", kind: "x")).not_to be_success
      expect(described_class.call(user: nil, name: "C", muscle_group: "core")).not_to be_success
    end

    it "lets two users have the same private name" do
      expect(described_class.call(user:, name: "Fly", muscle_group: "chest")).to be_success
      expect(described_class.call(user: other, name: "Fly", muscle_group: "chest")).to be_success
    end

    it "rejects a private name equal to a global one only by the DB rule for globals, not for private" do
      expect(described_class.call(user:, name: "Squat", muscle_group: "legs")).to be_success
    end
  end

  describe Exercises::Search do
    it "finds by Polish or English name and filters by group" do
      expect(described_class.call(user:, query: "przysiad").map(&:slug)).to eq(%w[squat])
      expect(described_class.call(user:, query: "squat").map(&:slug)).to eq(%w[squat])
      expect(described_class.call(user:, muscle_group: "core").map(&:muscle_group).uniq).to eq(%w[core])
    end

    it "shows only own private exercises and treats LIKE wildcards literally" do
      Exercises::Create.call(user:, name: "Secret move", muscle_group: "arms")
      expect(described_class.call(user:, query: "secret").size).to eq(1)
      expect(described_class.call(user: other, query: "secret")).to be_empty
      expect(described_class.call(user:, query: "%")).to be_empty
    end

    it "returns nothing without a user and ignores an unknown group" do
      expect(described_class.call(user: nil)).to eq([])
      expect(described_class.call(user:, muscle_group: "zzz").size).to eq(40)
    end
  end
end
