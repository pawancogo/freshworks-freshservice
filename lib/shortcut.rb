class Shortcut

	KEY_BINDINGS = {
		:global	=> {
			:help 				=> "?",
			:save				=> "mod+return",
			:cancel				=> "esc",
			:search				=> "/",
			:status_dialog 		=> "mod+alt+return",
			:save_cuctomization => "mod+shift+s"
		},
		:app_nav => {
			dashboard: "g d",
			tickets: "g t",
			solutions: "g s",
			customers: "g c",
			reports: "g r",
			admin: "g a",
			ticket_new: "g n",
			projects: "g j",
			inventory: "g i",
			software: "g u",
			problems: "g p",
			changes: "g c",
			releases: "g l",
			cmdb: "g i",
			contracts: "g o",
			assets: "g i",
			board: "g b"
		},
		:pagination	=> {
			:previous			=> "alt+left",
			:next				=> "alt+right"
		},
		:ticket_list => {
			:ticket_show		=> "return",
			:select 			=> "x",
			:select_all 		=> "shift+x",
			:show_description	=> "space",
			:toggle_list_view	=> "shift+v",
			:unwatch			=> "w",
			:delete				=> "#",
			:pickup 			=> "@",
			:spam				=> "!",
			:close				=> "~",
			:silent_close		=> "alt+shift+`",
			:undo				=> "z",
			:reply				=> "r",
			:forward			=> "f",
			:add_note			=> "n",
			:add_task => "t"
		},
		:problem_list => {
			:ticket_show => "return", 
			:select => "x", 
			:select_all => "shift+x", 
			:toggle_list_view	=> "shift+v",
			:delete => "#", 
			:pickup => "@", 
			:close => "~",
			:silent_close => "alt+shift+`", 
			:undo => "z", 
			:add_note => "n", 
			:add_task => "t"
		},
		:change_list => {
			:ticket_show => "return", 
			:select => "x", 
			:toggle_list_view	=> "shift+v",
			:select_all => "shift+x", 
			:delete => "#", 
			:pickup => "@", 
			:close => "~",
			:silent_close => "alt+shift+`", 
			:undo => "z", 
			:add_note => "n", 
			:add_task => "t"
		},
		:release_list => {
			:ticket_show => "return", 
			:select => "x", 
			:toggle_list_view	=> "shift+v",
			:select_all => "shift+x", 
			:delete => "#", 
			:pickup => "@", 
			:close => "~",
			:silent_close => "alt+shift+`", 
			:undo => "z", 
			:add_note => "n", 
			:add_task => "t"
		},
		:ticket_detail	=> {
			:toggle_watcher		=> "w",
			:reply 				=> "r",
			:forward			=> "f",
			:add_note			=> "n",
			:close				=> "~",
			:silent_close		=> "alt+shift+`",
			:add_time			=> "m",
			:spam				=> "!",
			:delete				=> "#",
			:show_activities_toggle	=> "}",
			:properties			=> "p",
			:expand				=> "]",
			:undo				=> "z",
			:select_watcher		=> "shift+w",
			:go_to_next			=> ['j', 'down'],
			:go_to_previous		=> ['k', 'up'],
			:scenario			=> "s",
			:collaboration		=> "d"
		},
		:problem_detail => {
			:add_note => "n", 
			:close => "~", 
			:silent_close => "alt+shift+`", 
			:add_time => "m", 
			:delete => "#", 
			:properties => "p", 
			:undo => "z"
		},
		:portal_customizations  => {
			:preview			=> "mod+shift+p"
		}
	}

	MODIFIER_KEYS = {
		:ctrl 		=> {
			:mac 		=> "&#8984;",
			:windows 	=> "Ctrl",
			:linux 		=> "Ctrl"
		},
		:shift 		=> {
			:mac 		=> "&#8679;",
			:windows 	=> "Shift",
			:linux	 	=> "Shift"
		},
		:alt 		=> {
			:mac 		=> "&#8997;",
			:windows 	=> "Alt",
			:linux 		=> "Alt"
		},
		:enter		=> {
			:mac 		=> "Return",
			:windows 	=> "Enter",
			:linux 		=> "Enter"
		}
	}

	def self.get(key)
		keys = key.split('.')
		current = KEY_BINDINGS
		(keys || []).each do |k|
			k = k.to_sym
			break unless current.has_key?(k)
			return current[k] unless current[k].is_a? Hash
			current = current[k]
		end

		nil
	end

end
