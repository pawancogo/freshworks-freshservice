window.BRConfigDataTransformer = {
    normalizeActionData: function(brRecord, normalizeMapping) {
        if (!brRecord) return;
        let actionData = brRecord.action_data["action"] || []
        actionData.forEach(action => {
            let values = [];
            action.name.forEach(field => {
                const execModes = action.execute_on && action.execute_on[field];
                if (!execModes) {
                    values.push(field);
                } else {
                    const key = [...execModes].sort().join(",");
                    const prefix = normalizeMapping[key];
                    values.push(prefix + field);
                }
            });
            action.name = values;
            delete action.execute_on;
        });
    },
    serializeActiondata: function(actions, serializeMapping) {
        actions['action'].forEach(function(action) {
            const fields = action["name"];
            const fieldMap = {};

            fields.forEach(field => {
                var matched = false;

                for (const [prefix, modes] of Object.entries(serializeMapping)) {
                    if (field.startsWith(prefix)) {
                        const ogField = field.replace(prefix, "");
                        fieldMap[ogField] = fieldMap[ogField] || {};
                        modes.forEach(mode => (fieldMap[ogField][mode] = true));
                        matched = true;
                        break;
                    }
                }

                if (!matched) {
                    // plain field → default
                    fieldMap[field] = fieldMap[field] || {};
                    fieldMap[field].default = true;
                }
            });

            action["name"] = Object.keys(fieldMap);
            let execute_on = {};

            Object.entries(fieldMap).forEach(([key, flags]) => {
                const modes = Object.keys(flags).filter(mode => flags[mode]);
                if (modes.length === 1 && modes[0] === "default") return;
                if (modes.length > 0) {
                    execute_on[key] = modes;
                }
            });
            if (Object.keys(execute_on).length > 0) {
                action["execute_on"] = execute_on;
            }
        });
        return actions;
    }
};