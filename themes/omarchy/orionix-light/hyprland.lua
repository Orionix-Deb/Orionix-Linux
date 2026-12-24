-- Orionix Light: hairline monochrome borders.
local active_border_color = { colors = { "rgba(111111ee)", "rgba(8c8c8caa)" }, angle = 45 }
local inactive_border_color = "rgb(d6d6d6)"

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
