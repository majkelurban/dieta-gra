module Supplements
  # Result of a Supplements:: service: `supplement` and `error` (nil on success).
  Result = Data.define(:supplement, :error) do
    def success? = error.nil?
  end
end
