/**
 * D42 Inventory Data Source IDs
 * These IDs map to different D42 inventory object types used in lookup fields
 */
export const DATA_SOURCE_IDS = {
	ASSETS: "10",           // D42 Assets (hardware assets like servers, laptops, etc.)
	BUSINESS_APPS: "11",    // D42 Business Applications (software applications)
	DEVICES: "12",          // D42 Devices (network devices, switches, routers, etc.)
	RESOURCES: "13"         // D42 Resources (cloud resources, virtual machines, containers, etc.)
};

/**
 * Array of all D42 inventory data source IDs for easy checking
 * Used to determine if a lookup field is a D42 inventory lookup
 */
export const ALL_D42_INVENTORY_DATA_SOURCES = [
	DATA_SOURCE_IDS.ASSETS,
	DATA_SOURCE_IDS.BUSINESS_APPS,
	DATA_SOURCE_IDS.DEVICES,
	DATA_SOURCE_IDS.RESOURCES
];
