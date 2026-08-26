class Mobile::TodoController < ApplicationController
	include ReadsToSlave
	include Mobile::Constants

	def todo_list
		render :json => {:results => todo_items}
	end

	def todo_count 
		render :json => {:results => get_count_info } 
	end

	def overdue_count
		render :json => {:results => {:overdue_count => get_count_info(:overdue_todo).values.sum} }
	end

	def overdue_list
		render :json => {:results => todo_items(:overdue_todo)}
	end

	private

	def due_date
		begin
	  	params[:date].blank? ? Time.zone.now : Time.zone.parse(params[:date])
	  rescue => e
	  	Time.zone.now
	  end
	end

	def get_count_info(type= :day_todo)
		todo = Mobile::Todo.new(due_date, type)
		ticket_count = todo.get_estickets_by_due_date(true) 
		change_count = todo.get_changes_by_end_date_count 
		task_count   = todo.get_tasks_by_due_date_count
		{:ticket_count => ticket_count, :change_count => change_count, :task_count => task_count }
	end

	def todo_items(todo_type= :day_todo)
		results, items = [], []
		todo = Mobile::Todo.new(due_date, todo_type)
		#Tickets
		#tickets = get_tickets_by_due_date(date)
		items << todo.get_estickets_by_due_date
		items <<  todo.get_tasks_by_due_date
		if todo.view_changes_privilege?
			items << todo.get_changes_by_end_date
		end
		items.flatten!

		items.each do |item|
			type = TODO_ITEM_MAP[item.class.name][:name]
			results.push(Mobile::TodoItem.new(type, item))
		end
		if todo_type == :day_todo
			#weight would be non-zero in all cases. Hence doing this way to avoid two traversals
			results = results.sort_by { |item| -item.weight }
		elsif todo_type == :overdue_todo
			#for overdue sorting is done on due_date
			results = results.sort_by { |item| item.due_by }
		end
		results.map { |r| 
			item_json = r.item.to_mob_json_index
			if todo_type == :overdue_todo
				item_map = TODO_ITEM_MAP[r.item.class.name]
				json = item_json[item_map[:attr]]
				json[:due_date] = r.item.send(item_map[:column])
			end
			item_json
		}
	end	
end