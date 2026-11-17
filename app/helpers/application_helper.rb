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

  TAG_CHIP_SIZES = { md: "px-2.5 py-0.5 text-xs", sm: "px-2 py-px text-[11px]" }.freeze

  # A coloured tag pill; `element` is :li inside a list, :span inline.
  def tag_chip(tag, size: :md, element: :span)
    content_tag(element, tag.tag, class: "rounded-full border #{TAG_CHIP_SIZES.fetch(size)} #{tag_color(tag.tag)}")
  end
end
