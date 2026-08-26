const COMPONENT_TYPES = { SERVICE: 1, GROUP: 2 };

function serializeComponent(component) {
	return {
		id: component.id,
		name: component.name,
		type: component.type,
		type_id: component.typeId,
		status: component.status,
		position: component.position,
		settings: component.settings,
		components: component.components?.models?.map(serializeComponent) || []
	};
}

function createComponentModel(server, componentData) {
	const modelName = componentData.type === COMPONENT_TYPES.GROUP ? 'status-group' : 'status-service';
	const { components, ...dataWithoutComponents } = componentData;

	const newComponent = server.create(modelName, dataWithoutComponents);

	if (components?.length > 0) {
		const nestedModels = components.map(nestedData => createComponentModel(server, nestedData));
		newComponent.update({ components: nestedModels });
	}

	if (componentData.settings?.workspace_id !== undefined) {
		newComponent.update({
			settings: {
				...newComponent.settings,
				workspace_id: componentData.settings.workspace_id
			}
		});
	}
	
	return newComponent;
}

export default function serviceComponentRoutes(server) {
	server.get(
		'/api/_/status/pages/:id/service-components',
		function (schema, request) {
			let statusPage = schema.statusPages.find(request.params.id);
			let components = statusPage?.components || [];
			let componentsSerialized = components.models.map((component) => {
				const componentSerialized = this.serialize(component);
				return componentSerialized[component.modelName.replace('-', '_')];
			});

			return {
				service_components: componentsSerialized,
			};
		}
	);

	server.post('/api/_/status/pages/:id/service-components',
		function(schema, request) {
			const requestBody = JSON.parse(request.requestBody);
			const statusPage = schema.statusPages.find(request.params.id);
			const componentsArray = requestBody.service_components || [];
			const createdComponents = componentsArray.map(componentData => {
				const newComponent = createComponentModel(server, componentData);
				
				// Associate with status page
				if (statusPage) {
					statusPage.update({
						components: [...statusPage.components.models, newComponent]
					});
				}
				
				return serializeComponent(newComponent);
			});
			
			return {
				service_components: createdComponents
			};
	})
}
