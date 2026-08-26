export default [
    {
        id: 219,
        status: 2,
        due_date: "2020-12-28T17:00:00+05:30",
        title: "New task",
        description: "description",
        created_at: "2020-12-24T15:26:24+05:30",
        closed_at: "2020-12-24T16:30:24+05:30",
        human_display_id: "TSK-219",
        deleted: false,
        agent: {},
        group: {},
        group_id: null,
        workspace_id: 2,
        notify_before: 0,
        status_name: 'In progress',
        taskable_type : "Helpdesk::Ticket",
        choice_options: {
            ola_timer: "true",
            deleted: "false"
        },
        stack_rank: 1
    },
    {
        id: 220,
        status: 1,
        due_date: "2020-12-31T17:00:00+05:30",
        title: "New task 2",
        created_at: "2020-12-24T15:26:51+05:30",
        closed_at: "2020-12-24T16:45:51+05:30",
        human_display_id: "TSK-220",
        deleted: false,
        agent: {
            id: 1,
            name: "Support"
        },
        description: "description",
        group: {
            id: 9,
            name: "Capacity Management Team"
        },
        group_id: 9,
        workspace_id: 2,
        notify_before: 1800,
        status_name: 'Open',
        taskable_type : "Helpdesk::Ticket",
        choice_options: {
            ola_timer: "true",
            deleted: "false"
        },
        stack_rank: 2
    },
    {
        id: 222,
        status: 2,
        due_date: "2021-01-08T17:00:00+05:30",
        title: "Ember task list page",
        created_at: "2021-01-07T14:39:27+05:30",
        human_display_id: "TSK-222",
        deleted: false,
        workspace_id: 2,
        agent: {},
        status_name: 'In progress',
        taskable_type : "Helpdesk::Ticket",
        choice_options: {
            ola_timer: "true",
            deleted: "false"
        },
        stack_rank: 3
    },
    {
        id: 223,
        status: 3,
        due_date: "2026-01-21T17:00:00+05:30",
        title: "With long due date",
        created_at: "2021-01-08T12:04:03+05:30",
        closed_at: "2021-01-08T12:04:03+05:30",
        human_display_id: "TSK-223",
        deleted: false,
        agent: {},
        description: "description",
        group: {},
        group_id: null,
        workspace_id: 2,
        notify_before: 0,
        status_name: 'Completed',
        taskable_type : "Helpdesk::Ticket",
        choice_options: {
            ola_timer: "false",
            deleted: "false"
        },
        stack_rank: 4
    }
]