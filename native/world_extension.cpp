#include "gdextension_interface.h"
#include "world_rules.hpp"
#include <stddef.h>

namespace {

constexpr auto class_name = "AshenWorld";
constexpr auto int_type = GDEXTENSION_VARIANT_TYPE_INT;
constexpr auto int_metadata = GDEXTENSION_METHOD_ARGUMENT_METADATA_INT_IS_INT64;

GDExtensionInterfaceGetProcAddress get_proc;
GDExtensionInterfaceStringNameNewWithLatin1Chars make_name;
GDExtensionInterfaceStringNewWithUtf8Chars make_string;
GDExtensionPtrDestructor destroy_name;
GDExtensionPtrDestructor destroy_string;
GDExtensionVariantFromTypeConstructorFunc write_int;
GDExtensionTypeFromVariantConstructorFunc read_int;
GDExtensionInterfaceVariantGetType variant_type;

template<class Function>
Function api(const char *name) {
    return reinterpret_cast<Function>(get_proc(name));
}

// Godot's String and StringName each occupy one pointer on wasm32 and x86-64.
struct Name {
    explicit Name(const char *text) { make_name(&data, text, false); }
    ~Name() { destroy_name(&data); }
    uintptr_t data;
};

template<auto Function, size_t Count>
void call(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args,
        GDExtensionInt count, GDExtensionVariantPtr result, GDExtensionCallError *error) {
    if (count != GDExtensionInt(Count)) {
        if (count < GDExtensionInt(Count)) {
            error->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS;
        } else {
            error->error = GDEXTENSION_CALL_ERROR_TOO_MANY_ARGUMENTS;
        }
        error->expected = Count;
        return;
    }
    int64_t values[Count];
    for (size_t i = 0; i < Count; ++i) {
        if (variant_type(args[i]) != int_type) {
            error->error = GDEXTENSION_CALL_ERROR_INVALID_ARGUMENT;
            error->argument = int32_t(i);
            error->expected = int_type;
            return;
        }
        read_int(&values[i], const_cast<GDExtensionVariantPtr>(args[i]));
    }
    int64_t value;
    if constexpr (Count == 4) {
        value = Function(values[0], values[1], values[2], values[3]);
    } else if constexpr (Count == 3) {
        value = Function(values[0], values[1], values[2]);
    } else {
        value = Function(values[0], values[1]);
    }
    write_int(result, &value);
    error->error = GDEXTENSION_CALL_OK;
}

template<auto Function, size_t Count>
void bind(GDExtensionClassLibraryPtr library, Name &owner, const char *name, Name (&arguments)[Count]) {
    Name method_name(name);
    Name empty_name("");
    uintptr_t empty_string;
    make_string(&empty_string, "");
    GDExtensionPropertyInfo result{int_type, &empty_name.data, &empty_name.data, 0, &empty_string, 6};
    GDExtensionPropertyInfo arg_info[Count];
    GDExtensionClassMethodArgumentMetadata metadata[Count];
    for (size_t i = 0; i < Count; ++i) {
        arg_info[i] = {int_type, &arguments[i].data, &empty_name.data, 0, &empty_string, 6};
        metadata[i] = int_metadata;
    }
    GDExtensionClassMethodInfo method{};
    method.name = &method_name.data;
    method.call_func = call<Function, Count>;
    method.method_flags = GDEXTENSION_METHOD_FLAG_STATIC;
    method.has_return_value = true;
    method.return_value_info = &result;
    method.return_value_metadata = int_metadata;
    method.argument_count = Count;
    method.arguments_info = arg_info;
    method.arguments_metadata = metadata;
    api<GDExtensionInterfaceClassdbRegisterExtensionClassMethod>("classdb_register_extension_class_method")(
        library, &owner.data, &method);
    destroy_string(&empty_string);
}

void initialize(void *library, GDExtensionInitializationLevel level) {
    if (level != GDEXTENSION_INITIALIZATION_SCENE) {
        return;
    }
    Name owner(class_name);
    Name parent("Object");
    GDExtensionClassCreationInfo6 creation{};
    creation.is_abstract = true;
    creation.is_exposed = true;
    creation.free_instance_func = [](void *, GDExtensionClassInstancePtr) {};
    api<GDExtensionInterfaceClassdbRegisterExtensionClass6>("classdb_register_extension_class6")(
        library, &owner.data, &parent.data, &creation);
    Name cell_args[]{Name("seed"), Name("stage"), Name("x"), Name("y")};
    Name spawn_args[]{Name("level"), Name("base"), Name("active")};
    Name kind_args[]{Name("seconds"), Name("roll")};
    bind<world_rules::cell_data>(library, owner, "cell_data", cell_args);
    bind<world_rules::spawn_count>(library, owner, "spawn_count", spawn_args);
    bind<world_rules::spawn_kind>(library, owner, "spawn_kind", kind_args);
}

void deinitialize(void *library, GDExtensionInitializationLevel level) {
    if (level == GDEXTENSION_INITIALIZATION_SCENE) {
        Name owner(class_name);
        api<GDExtensionInterfaceClassdbUnregisterExtensionClass>("classdb_unregister_extension_class")(
            library, &owner.data);
    }
}

}

#if defined(_WIN32)
#define ASHEN_EXPORT __declspec(dllexport)
#else
#define ASHEN_EXPORT __attribute__((visibility("default")))
#endif

extern "C" ASHEN_EXPORT GDExtensionBool ashen_world_init(GDExtensionInterfaceGetProcAddress lookup,
        GDExtensionClassLibraryPtr library, GDExtensionInitialization *init) {
    get_proc = lookup;
    make_name = api<GDExtensionInterfaceStringNameNewWithLatin1Chars>("string_name_new_with_latin1_chars");
    make_string = api<GDExtensionInterfaceStringNewWithUtf8Chars>("string_new_with_utf8_chars");
    const auto destructor = api<GDExtensionInterfaceVariantGetPtrDestructor>("variant_get_ptr_destructor");
    destroy_name = destructor(GDEXTENSION_VARIANT_TYPE_STRING_NAME);
    destroy_string = destructor(GDEXTENSION_VARIANT_TYPE_STRING);
    write_int = api<GDExtensionInterfaceGetVariantFromTypeConstructor>("get_variant_from_type_constructor")(int_type);
    read_int = api<GDExtensionInterfaceGetVariantToTypeConstructor>("get_variant_to_type_constructor")(int_type);
    variant_type = api<GDExtensionInterfaceVariantGetType>("variant_get_type");
    init->minimum_initialization_level = GDEXTENSION_INITIALIZATION_SCENE;
    init->userdata = library;
    init->initialize = initialize;
    init->deinitialize = deinitialize;
    return true;
}
