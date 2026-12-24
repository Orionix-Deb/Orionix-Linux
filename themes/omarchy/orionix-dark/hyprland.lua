-- Orionix Dark: hairline monochrome borders.
local active_border_color = { colors = { "rgba(e8e8e8ee)", "rgba(6f6f6faa)" }, angle = 45 }
local inactive_border_color = "rgb(242424)"

hl.config({
  general = {
    col = {
      active_border = active_border_color,
      inactive_border = inactive_border_color,
    },
  },
  group = {
    col = {
      border_active = active_border_color,
      border_inactive = inactive_border_color,
    },
  },
  decoration = {
    rounding = 10,
    rounding_power = 3,
  },
})
