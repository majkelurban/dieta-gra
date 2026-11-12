module ApplicationHelper
  # Literal class strings, so Tailwind finds them.
  TAG_COLORS = [
    "border-red-400/40 bg-red-400/15 text-red-300",
    "border-orange-400/40 bg-orange-400/15 text-orange-300",
    "border-amber-400/40 bg-amber-400/15 text-amber-300",
    "border-lime-400/40 bg-lime-400/15 text-lime-300",
    "border-emerald-400/40 bg-emerald-400/15 text-emerald-300",
    "border-teal-400/40 bg-teal-400/15 text-teal-300",
    "border-sky-400/40 bg-sky-400/15 text-sky-300",
    "border-indigo-400/40 bg-indigo-400/15 text-indigo-300",
    "border-violet-400/40 bg-violet-400/15 text-violet-300",
    "border-pink-400/40 bg-pink-400/15 text-pink-300"
  ].freeze

  # The same tag always gets the same colour (derived from its text).
  def tag_color(tag) = TAG_COLORS[Zlib.crc32(tag.to_s.downcase) % TAG_COLORS.size]
end
