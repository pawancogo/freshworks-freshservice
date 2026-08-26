import { A } from "@ember/array";
import { set } from '@ember/object';

import { getPCRPaginateFilterIndex} from '../helpers/paginate';
import { getPaginatedDataFromArray } from '../helpers/paginate';

import Response from 'ember-cli-mirage/response';

function getData(schema, request) {
    function getTaskList(taskList, params) {
        if (!params.status) {
            // "All tasks" filter - status not send in params
            return taskList;
        }
        const COMPLETED_TASK = 3;
        if (params.status === 'closed') {
            taskList = taskList.filter(task => task.status === COMPLETED_TASK);
        } else {
            taskList = taskList.filter(task => task.status !== COMPLETED_TASK);
        }
        return taskList;
    }

    let params = request.queryParams;

    let tasks = schema.db.tasks;
    let perPage = params.per_page || 30;
    let page = params.page || 1;
    // let offset = params.offset || null;
    let has_next = false;

    tasks = getTaskList(tasks, params);

    let paginated = getPaginatedDataFromArray(tasks, perPage, page);

    has_next = paginated.has_next;

    return {
        tasks: paginated.data,
        meta: {
            has_next
        }
    }
}

export default function taskRoutes(server) {

    server.get("/api/_/tickets/:id/tasks", (schema, request) => {
        return getData(schema, request);
    });

    server.post("/api/_/tickets/:id/tasks", (schema, request) => {
        let requestBody = JSON.parse(request.requestBody);

        if(requestBody?.title?.includes('<script>')) {
            return new Response(400, {}, {
                description: "Validation failed",
                errors: [
                    {
                        field: "title",
                        message: "can't be blank",
                        code: "invalid_value"
                    }
                ]
            });
        }

		let task = schema.create('task', requestBody);

		return {
			task: {
				id: task.id,
                human_display_id: `TSK-${task.id}`,
				status: task.status,
				title: task.title,
				description: task.description,
				agent: {
                    id: task.owner_id,
                    name: "Support FS"
                },
				group: {
                    id: task.group,
                    name: "Capacity Management Team"
                },
                notify_before: task.notifyBefore,
                due_date: task.dueDate,
                taskable_type: 'Helpdesk::Ticket'
			}
		};

    })

    server.put('api/_/tickets/:id/tasks/update-dependency', (schema) => {
        let allTasks = A(schema.db.tasks);
        return { tasks: allTasks.filter((t) => !t.deleted) };
    });

    server.put('api/_/tickets/:id/tasks/update', (schema, request) => {
        const requestBody = JSON.parse(request.requestBody);
        if (requestBody.action === 'create') {
            delete requestBody.reorder_params;
            delete requestBody.action;
            schema.create('task', requestBody);
        } else {
            const task = A(schema.tasks.find(requestBody.id));
            if (requestBody.action === 'delete') {
                task.update({ deleted: true });
            }
        }
        let allTasks = A(schema.db.tasks);
        return { tasks: allTasks.filter((t) => !t.deleted) };
    });

    server.get('/api/_/tickets/:id/tasks/:task_id', (schema, request) => {
        const task = A(schema.tasks.find(request.params.task_id));

        if(task.group === undefined) {
            set(task.attrs, "description", "description here")
            set(task.attrs, "group", {});
            set(task.attrs, "notify_before", 0);
        }

        if(request.queryParams.include === 'taskable') {
            const ticket = A(schema.tickets.find(request.params.id));
            ticket.status = { id: ticket.status };
            set(task.attrs, "taskable", ticket);
        }
        return task;
    })

    server.put("/api/_/tickets/:id/tasks/:task_id", (schema, request) => {
        const task = A(schema.tasks.find(request.params.task_id));
        const requestBody = JSON.parse(request.requestBody);

        task.update(requestBody);

        if(Object.prototype.hasOwnProperty.call(requestBody, 'status')) {
            if(task.status == 3)
                task.update({status: 3});
            else
                task.update({status: 1});

            delete requestBody.status;
        }

        return task;
    });

    server.delete("/api/_/tickets/:id/tasks/:task_id", (schema, request) => {
        const task = A(schema.tasks.find(request.params.task_id));
        task.update({deleted: true});
        return new Response(204, {}, {});
    });

    server.patch("/api/_/tickets/:id/tasks/:task_id/restore", (schema, request) => {
        const task = A(schema.tasks.find(request.params.task_id));
        task.update({ deleted: false });
        return new Response(204, {}, {});
    });

	server.get('/api/_/ticket_task_fields', (schema) => {
		let fields = A(schema.db.ticketTaskFields);

		return {
			ticket_task_fields: fields
		};
	});
    server.get('/api/_/problem_task_fields', (schema) => {
		let fields = A(schema.db.problemTaskFields);

		return {
			problem_task_fields: fields
		};
	});
    server.get('/api/_/change_task_fields', (schema) => {
		let fields = A(schema.db.changeTaskFields);

		return {
			change_task_fields: fields
		};
	});
    server.get('/api/_/release_task_fields', (schema) => {
		let fields = A(schema.db.releaseTaskFields);

		return {
			release_task_fields: fields
		};
	});

    server.post('/api/_/tasks/filtered-index', (schema, request) => {
        return getPCRPaginateFilterIndex(schema, request, 'tasks');
    });


    // Task dashboard APIs
    server.get('/api/_/tasks', (schema, request) => {
        let tasks = A(schema.db.tasks);
        let totalTaskCount = tasks.length;

        // Only count response
        if (request.queryParams.only == 'count') {
            return {
                tasks: [],
                count: totalTaskCount,
            };
        }

        // Pagination checks
        let per_page = +request.queryParams.per_page || 30;
        let offset = request.queryParams.offset;
        let from, to;

        if (offset) {
            from = offset;
            to = from + per_page;
        } else {
            let pageNo = request.queryParams.page || 1;

            from = per_page * (pageNo - 1);
            to = per_page * pageNo;
        }

        tasks = tasks.slice(from, to);

        return {
            tasks,
            meta: {
                count: totalTaskCount,
                has_next: to < totalTaskCount
            },
        };
    });

    server.put('/api/_/tasks/update_multiple', () => {
        return { errors: [] }
    });

    server.get('/api/_/tasks/headers', (schema) => {
      return { headers: schema.db.taskTableHeaders };
    });

    server.post('/api/_/tasks/headers', (schema,request) => {
      let selectedColumns = Object.keys(JSON.parse(request.requestBody).columns);

      schema.taskTableHeaders.all().models.forEach(header => {
        header.update({selected: selectedColumns.includes(header.name)});
      });

      return { headers: schema.db.taskTableHeaders };
    });

    server.get('/api/_/task_filters/:id', (schema, request) => {
        const filterId = request.params.id;
        return { task_filter: A(schema.db.taskFilters).findBy('id', filterId) };
    });

    server.get('/api/_/task_filters', (schema) => {
        let models = schema.taskFilters.all().models;
        return {
            task_filters: models,
            meta: { editable_filter_ids: models.map((m) => m.id) },
        };
    });

    server.post('/api/_/task_filters', (schema, request) => {
        const filterData = JSON.parse(request.requestBody);
        return schema.create('task-filter', { ...filterData, visibility: filterData.visibility || 1, id: 3, default: false }); // all agents visibility
    });

    // 25.
    server.put('/api/_/task_filters/:id', (schema, request) => {
        const payload = JSON.parse(request.requestBody);
        const filter = schema.taskFilters.find(request.params.id);
        filter.update(payload);
        return filter;
    });

    // 26.
    server.delete('/api/_/task_filters/:id', (schema, request) => {
        const filter = schema.taskFilters.find(request.params.id);
        filter.destroy();
        return new Response(204, {}, {});
    });

    server.delete('/api/_/tasks/delete_multiple', (schema, request) => {
        let ids = request.queryParams.ids.split(',').map(id => +id);
        ids.forEach(id => {
            let task = schema.tasks.find(id);
            task.destroy();
        });
        return new Response(204, {}, {});
    });

    server.patch('/api/_/tasks/quick_action', async (schema, request) => {
        let requestBody = JSON.parse(request.requestBody);
        let task = A(schema.db.tasks).findBy('id', requestBody.id.toString());

        switch (requestBody.assign) {
            case 'status':
                task.status = requestBody.value;
                break;
            case 'agent_group':
                task.agent_id = requestBody.sub_value;
                break;
        }
        return { task };
    });

    server.put('/api/_/tasks/restore_multiple', () => {
        return { "success": true }
    });

    server.get('/api/_/tasks/freshrelease_project_task/:id', (schema, request) => {
        let task = A(schema.db.tasks).findBy('human_display_id', request.params.id);

        return { task };
    });
}
