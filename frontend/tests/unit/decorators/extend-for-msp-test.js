import { module, test } from 'qunit';
import extendForMSP, {
	EXTENSION_TYPE,
} from 'freshservice/decorators/extend-for-msp';

module('Unit | Decorator | extendForMSP', function () {
	test('it tracks methods in the parent class', function (assert) {
		class ParentClass {
			@extendForMSP(EXTENSION_TYPE.PARENT)
			parentMethod() {
				return 'Parent Method';
			}
		}

		const extensions = ParentClass.mspExtensions;

		assert.ok(extensions, 'mspExtensions array is initialized');
		assert.equal(extensions.length, 1, 'One method is tracked');
		assert.deepEqual(
			extensions[0],
			{
				propertyType: 'method',
				propertyKey: 'parentMethod',
				extensionType: EXTENSION_TYPE.PARENT,
			},
			'Correct metadata is tracked for the parent method'
		);
	});

	test('it tracks methods in the child class', function (assert) {
		class ParentClassExtension {
            @extendForMSP(EXTENSION_TYPE.PARENT)
			parentMethod() {
				return 'Parent Method';
			}
		}

		class ChildClassExtension extends ParentClassExtension {
			@extendForMSP(EXTENSION_TYPE.CHILD)
			childMethod() {
				return 'Child Method';
			}
		}

		const chlidExtensions = ChildClassExtension.mspExtensions;
        const parentExtensions = ParentClassExtension.mspExtensions;

		assert.ok(chlidExtensions, 'child mspExtensions array is initialized');
        assert.ok(parentExtensions, 'parent mspExtensions array is initialized');
		assert.equal(
			chlidExtensions.length,
			2,
			'One method is tracked in the child class'
		);
		assert.deepEqual(
			chlidExtensions[1],
			{
				propertyType: 'method',
				propertyKey: 'childMethod',
				extensionType: EXTENSION_TYPE.CHILD,
			},
			'Correct metadata is tracked for the child method'
		);
        assert.deepEqual(
			chlidExtensions[0],
			{
				propertyType: 'method',
				propertyKey: 'parentMethod',
				extensionType: EXTENSION_TYPE.PARENT,
			},
			'Correct metadata is tracked for the child method'
		);
	});

	test('it tracks plain properties', function (assert) {
		class TestClass {
			@extendForMSP(EXTENSION_TYPE.PARENT)
			testProperty = 'Test Property';
		}

		const extensions = TestClass.mspExtensions;

		assert.ok(extensions, 'mspExtensions array is initialized');
		assert.equal(extensions.length, 1, 'One property is tracked');
		assert.deepEqual(
			extensions[0],
			{
				propertyType: 'property',
				propertyKey: 'testProperty',
				extensionType: EXTENSION_TYPE.PARENT,
			},
			'Correct metadata is tracked for the property'
		);
	});

	test('it tracks getters', function (assert) {
		class TestClass {
			@extendForMSP(EXTENSION_TYPE.PARENT)
			get testGetter() {
				return 'Test Getter';
			}
		}

		const extensions = TestClass.mspExtensions;

		assert.ok(extensions, 'mspExtensions array is initialized');
		assert.equal(extensions.length, 1, 'One getter is tracked');
		assert.deepEqual(
			extensions[0],
			{
				propertyType: 'method',
				propertyKey: 'testGetter',
				extensionType: EXTENSION_TYPE.PARENT,
			},
			'Correct metadata is tracked for the getter'
		);
	});

	test('it tracks multiple properties and methods', function (assert) {
		class TestClass {
			@extendForMSP(EXTENSION_TYPE.PARENT)
			testProperty = 'Test Property';

			@extendForMSP(EXTENSION_TYPE.PARENT)
			get testGetter() {
				return 'Test Getter';
			}

			@extendForMSP(EXTENSION_TYPE.PARENT)
			testMethod() {
				return 'Test Method';
			}
		}

		const extensions = TestClass.mspExtensions;

		assert.ok(extensions, 'mspExtensions array is initialized');
		assert.equal(
			extensions.length,
			3,
			'Three properties/methods are tracked'
		);
		assert.deepEqual(
			extensions,
			[
				{
					propertyType: 'property',
					propertyKey: 'testProperty',
					extensionType: EXTENSION_TYPE.PARENT,
				},
				{
					propertyType: 'method',
					propertyKey: 'testGetter',
					extensionType: EXTENSION_TYPE.PARENT,
				},
				{
					propertyType: 'method',
					propertyKey: 'testMethod',
					extensionType: EXTENSION_TYPE.PARENT,
				},
			],
			'Correct metadata is tracked for all properties and methods'
		);
	});

	test('it does not interfere with the original behavior of methods', function (assert) {
		class TestClass {
			@extendForMSP(EXTENSION_TYPE.PARENT)
			testMethod() {
				return 'Original Behavior';
			}
		}

		const instance = new TestClass();
		assert.equal(
			instance.testMethod(),
			'Original Behavior',
			'The original behavior of the method is preserved'
		);
	});
});
