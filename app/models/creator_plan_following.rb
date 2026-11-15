class CreatorPlanFollowing < ApplicationRecord
  belongs_to :user
  belongs_to :creator_plan
end
