module UserHelpers
  def create_user(**attrs)
    User.create!({ email_address: "a@example.com", display_name: "Test", password: "secret123" }.merge(attrs))
  end
end

RSpec.configure { |c| c.include UserHelpers }
