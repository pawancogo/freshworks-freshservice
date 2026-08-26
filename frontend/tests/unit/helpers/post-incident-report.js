// Helper function to define properties with getters and setters using arrow functions
export const definePropertyWithGetterAndSetter = (obj, propName, initialValue) => {
    let value = initialValue;
    Object.defineProperty(obj, propName, {
        get: () => value,
        set: (newValue) => {
            value = newValue;
        },
        configurable: true,
    });
};