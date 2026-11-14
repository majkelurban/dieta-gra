module MeasurementsHelper
  # Inline SVG line chart for [[date, value], ...]; optional goal drawn as a dashed line. No JS, no library.
  def measurement_chart(points, goal: nil, width: 320, height: 140)
    return nil if points.size < 2

    values = points.map { _1.last.to_f } + [ goal&.to_f ].compact
    min, max = values.minmax
    max = min + 1 if max == min
    pad = (max - min) * 0.1
    lo = min - pad
    hi = max + pad
    d0 = points.first.first
    span = [ (points.last.first - d0).to_i, 1 ].max
    x = ->(d) { 8 + ((d - d0).to_i.to_f / span) * (width - 16) }
    y = ->(v) { 8 + (1 - ((v.to_f - lo) / (hi - lo))) * (height - 16) }
    path = points.map.with_index { |(d, v), i| "#{i.zero? ? 'M' : 'L'}#{x.(d).round(1)},#{y.(v).round(1)}" }.join(" ")
    goal_line = goal ? tag.line(x1: 8, x2: width - 8, y1: y.(goal).round(1), y2: y.(goal).round(1), stroke: "currentColor", "stroke-dasharray": "4 4", opacity: 0.5) : "".html_safe
    dots = points.map { |d, v| tag.circle(cx: x.(d).round(1), cy: y.(v).round(1), r: 2.5, fill: "currentColor") }.join.html_safe
    tag.svg(viewBox: "0 0 #{width} #{height}", class: "w-full text-accent", role: "img", "aria-label": t("measurements.chart"), data: { measurement_chart: true }) do
      safe_join([ goal_line, tag.path(d: path, fill: "none", stroke: "currentColor", "stroke-width": 2), dots ])
    end
  end

  def measurement_value(value, unit)
    return "–" if value.nil?

    "#{number_with_precision(value, precision: 1, strip_insignificant_zeros: true)} #{unit}"
  end

  # Plain number for an input value or placeholder; nil when there is none.
  def measurement_input(value) = value.nil? ? nil : number_with_precision(value, precision: 1, strip_insignificant_zeros: true)

  def measurement_unit(field) = field.to_s == "weight_kg" ? "kg" : (field.to_s == "body_fat_pct" ? "%" : "cm")

  def signed(delta)
    return "0" if delta.zero?

    "#{delta.positive? ? '+' : '−'}#{number_with_precision(delta.abs, precision: 1, strip_insignificant_zeros: true)}"
  end
end
