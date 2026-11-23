module Game
  # Level curve: level n starts at 100*(n-1)^2 XP (the curve of the old app), levels 1..50. Every 5 levels a new title
  # (locale game.titles, index `title_index`).
  module Level
    MAX = 50

    module_function

    def for_xp(xp) = [ Math.sqrt(xp.to_i / 100.0).floor + 1, MAX ].min

    def threshold(level) = 100 * (level - 1)**2

    def title_index(level) = (level - 1) / 5

    # { level:, into:, needed:, percent:, max: } for the progress bar.
    def progress(xp)
      level = for_xp(xp)
      return { level:, into: 0, needed: 0, percent: 100, max: true } if level >= MAX

      floor = threshold(level)
      needed = threshold(level + 1) - floor
      into = xp.to_i - floor
      { level:, into:, needed:, percent: (100.0 * into / needed).floor, max: false }
    end
  end
end
