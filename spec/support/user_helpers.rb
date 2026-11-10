module UserHelpers
  def create_user(**attrs)
    params = { email_address: "a@example.com", display_name: "Test", password: "secret123" }.merge(attrs)
    result = Users::Register.call(**params)
    raise ActiveRecord::RecordInvalid, result.user unless result.success?

    result.user
  end
end

RSpec.configure { |c| c.include UserHelpers }
