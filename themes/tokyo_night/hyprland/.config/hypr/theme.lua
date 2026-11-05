return {
	colors = {
		accent = "rgb(7aa2f7)",
		accent1 = "rgb(7aa2f7)",
		inactive = "rgb(565f89)",
		error = "rgb(f7768e)",
		warn = "rgb(ff9e64)",
		text = "rgb(c0caf5)",
		surface = "rgb(1a1b26)",
	},

	setup = function()
		hl.config({
			decoration = {
				blur = {
					size = 6,
					passes = 4,
					ignore_opacity = true,
					new_optimizations = true,
				},
			},
		})

		hl.layer_rule({
			name = "swaync-blur",
			match = { namespace = "^swaync-(control-center|notification-window)$" },
			blur = true,
			ignore_alpha = 0.3,
		})
	end,
}
