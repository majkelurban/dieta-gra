module Shopping
  # Writes lines (Shopping::Line::Data) into a list as items with their sources, in category order.
  module Fill
    module_function

    def call(list:, lines:, start_at:)
      lines.sort_by { [ _1.product.category.position, _1.product.category.name.to_s.downcase, _1.product.name.downcase ] }
           .each_with_index do |line, index|
        item = list.items.create!(product: line.product, name: line.product.name, quantity: line.quantity,
                                  unit: line.unit, position: start_at + index)
        line.entries.each { item.sources.create!(meal_plan_entry: _1) }
      end
    end
  end
end
