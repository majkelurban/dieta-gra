module Pantry
  # `item` is the pantry row (with errors on failure).
  Result = Data.define(:item, :success) do
    def success? = success
  end
end
