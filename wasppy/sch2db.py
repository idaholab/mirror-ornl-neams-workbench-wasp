import sys
from wasp import *

# - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -

indent_space = '    '
indent_level = 0
schema_rules = { 'ChildAtLeastOne',    'ChildAtMostOne',     'ChildCountEqual',
                 'ChildExactlyOne',    'ChildUniqueness',    'DecreaseOver',
                 'ExistsIn',           'IncreaseOver',       'MaxOccurs',
                 'MaxValExc',          'MaxValInc',          'MinOccurs',
                 'MinValExc',          'MinValInc',          'NotExistsIn',
                 'SumOver',            'SumOverGroup',       'ValEnums',
                 'ValType',            'Description',        'InputChoices',
                 'InputDefault',       'InputName',          'InputTmpl',
                 'InputType',          'InputVariants' }

# - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -

def indent():
    return indent_space * indent_level

def is_dec_or_rule(node):
    return node.isDecorative() or node.name() in schema_rules

def is_val(node):
    return node.name() == 'value'

def is_param_val(node):
    return is_val(node) and node.parent() and not is_object(node.parent())

def is_id(node):
    return node.name() == 'id' and len(node.value) == 0

def is_param(node):
    if is_dec_or_rule(node): return False
    for child in node:
        if not is_dec_or_rule(child) and not is_val(child):
            return False
    return True

def is_id_param(node):
    if is_dec_or_rule(node) or len(node.id) == 0 or len(node.id[0].value) > 0:
        return False
    for child in node:
        if not is_dec_or_rule(child) and not is_val(child) and not is_id(child):
            return False
    return True

def is_object(node):
    if is_dec_or_rule(node): return False
    for child in node:
        if not is_dec_or_rule(child) and not is_val(child) and not is_id(child):
            return True
    return False

def is_list(node):
    if is_dec_or_rule(node): return False
    for child in node:
        if not child.isDecorative() and not is_val(child):
            return False
    return len(node.value) > 0

def is_required(node):
    return len(node.MinOccurs) > 0 and int(node.MinOccurs[0]) > 0

def is_single(node):
    return len(node.MaxOccurs) > 0 and int(node.MaxOccurs[0]) == 1

def is_val_single(node):
    return len(node.value) > 0 and is_single(node.value[0])

# - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -

def get_desc_attr(node):
    desc_attr = ''
    if len(node.Description) > 0:
        desc_attr += ', Desc="' + str(node.Description[0]) + '"'
    return desc_attr

def is_number(value):
    if value is None: return False
    try: float(value)
    except ValueError: return False
    return True

def get_range_attr(node, rule):
    rule_val = ''
    if len(node.value) > 0 and len(node.value[0][rule]) > 0:
        rule_val = str(node.value[0][rule][0])
    elif len(node[rule]) > 0:
        rule_val = str(node[rule][0])
    if is_number(rule_val): return ', ' + rule + '=' + rule_val
    else:                   return ''

def get_enums_attr(node):
    rule_val = ''
    if len(node.value) > 0 and len(node.value[0].ValEnums) > 0:
        rule_val = node.value[0].ValEnums[0]
    elif len(node.ValEnums) > 0:
        rule_val = node.ValEnums[0]
    enums_attr = ''
    if rule_val:
        enums_attr = ', Enums=['
        for enum in rule_val:
            if not enum.isDecorative():
                if enum.name() == "REF": enums_attr += '*' + str(enum) + ', '
                else:                    enums_attr += '"' + str(enum) + '", '
        enums_attr = enums_attr[:-2] + ']'
    return enums_attr

def get_val_attrs(node):
    val_attrs = ''
    val_attrs += get_range_attr(node, 'MinValInc')
    val_attrs += get_range_attr(node, 'MinValExc')
    val_attrs += get_range_attr(node, 'MaxValInc')
    val_attrs += get_range_attr(node, 'MaxValExc')
    val_attrs += get_enums_attr(node)
    return val_attrs

def get_val_type(node):
    val_type = ''
    if len(node.value) > 0 and len(node.value[0].ValType) > 0:
        val_type = str(node.value[0].ValType[0])
    elif len(node.ValType) > 0:
        val_type = str(node.ValType[0])
    return val_type

def get_val_store(node):
    val_type = get_val_type(node)
    if   val_type == 'Int':  val_store = 'Int'
    elif val_type == 'Real': val_store = 'Float'
    else:                    val_store = 'Str'
    return ', Action=store' + val_store

# - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -

def write_initialize_method(node):
    global indent_level
    print(indent() + 'def __init__(self, params=None):')
    indent_level += 1
    print(indent() + 'self._definition = None')
    for child in node:
        if not is_dec_or_rule(child):
            print(indent() + 'self._' + child.name() + ' = None')
        # if is_object(child):
        #     print(indent() + 'self._' + child.name() + ' = self.' + child.name() + '()')
        # elif not is_dec_or_rule(child):
        #     print(indent() + 'self._' + child.name() + ' = None')
    indent_level -= 1

# - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -

def write_createfrom_method(node):
    global indent_level
    print(indent() + 'def createFrom(self, do:"DeserializedObject"):')
    indent_level += 1
    print(indent() + 'result = self.__class__()')

    for child in node:

        if is_id(child) or is_param_val(child):
            # - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -
            # if do["id_or_value"] is not None:
            #     result._id = do["id_or_value"]
            # - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -
            print(indent() + 'if do["' + child.name() + '"] is not None:')
            indent_level += 1
            print(indent() + 'result._' + child.name() + ' = do["' + child.name() + '"]')
            indent_level -= 1

        elif is_param(child):
            # - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -
            # if len(do["param_name"]) > 0:
            #     result._param_name = do["param_name"].value()
            #     or
            #     result._param_name = do["param_name"].valuelist()
            #     or
            #     result._param_name = [it.value() for it in do["param_name"]]
            #     or
            #     result._param_name = [it.valuelist() for it in do["param_name"]]
            # - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -
            print(indent() + 'if len(do["' + child.name() + '"]) > 0:')
            indent_level += 1
            value_access = 'value' if is_val_single(child) else 'valuelist'
            print(indent() + 'result._' + child.name() + ' = ', end='')
            if is_single(child):
                print('do["' + child.name() + '"].' + value_access + '()')
            else:
                print('[it.' + value_access + '() for it in do["' + child.name() + '"]]')
            indent_level -= 1

        elif is_object(child) or is_id_param(child):
            # - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -
            # if len(do["subobj"]) > 0:
            #     result._subobj = self.subobj().createFrom(do["subobj"])
            #     or
            #     result._subobj = [self.subobj().createFrom(it) for it in do["subobj"]]
            # - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -
            print(indent() + 'if len(do["' + child.name() + '"]) > 0:')
            indent_level += 1
            if is_single(child):
                print(indent() + 'result._' + child.name() + ' = self.' + child.name() + '().createFrom(do["' + child.name() + '"])')
            else:
                print(indent() + 'result._' + child.name() + ' = [self.' + child.name() + '().createFrom(it) for it in do["' + child.name() + '"]]')
            indent_level -= 1

    print(indent() + 'return result')
    indent_level -= 1

# - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -

def write_definition_method(node):
    global indent_level
    print(indent() + 'def definition(self):')
    indent_level += 1
    print(indent() + 'if self._definition is not None: return self._definition')
    print(indent() + '_obj = InputObject(' + get_desc_attr(node)[2:] + ')')

    for child in node:

        if is_id(child) or is_param_val(child):
            # - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -
            # _obj.createRequiredSingle("id_or_value", Desc="Description")
            # - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -
            print(indent() + '_obj.', end='')
            if is_required(child):
                if is_single(child): print('createRequiredSingle', end='')
                else:                print('createRequired',       end='')
            else:
                if is_single(child): print('createSingle',         end='')
                else:                print('create',               end='')
            print('("' + child.name() + '"' + get_val_attrs(child) + get_val_store(child) + ')')

        elif is_param(child):
            # - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -
            # _obj.createSingle("param_name", Desc="Description") \
            # - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -
            print(indent() + '_obj.', end='')
            if is_required(child):
                if is_single(child): print('createRequiredSingle', end='')
                else:                print('createRequired',       end='')
            else:
                if is_single(child): print('createSingle',         end='')
                else:                print('create',               end='')
            print('("' + child.name() + '"' + get_desc_attr(child) + ') \\')
            indent_level += 1

            # - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -
            #     .createRequiredSingle("value")
            # - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -
            print(indent() + '.', end='')
            if is_val_single(child): print('createRequiredSingle', end='')
            else:                    print('createRequired',       end='')
            print('("value"' + get_val_attrs(child) + get_val_store(child) + ')')
            indent_level -= 1

        elif is_object(child) or is_id_param(child):
            # - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -
            # _obj.addRequiredSingle("subobj", self.subobj().definition())
            # - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -
            print(indent() + '_obj.', end='')
            if is_required(child):
                if is_single(child): print('addRequiredSingle', end='')
                else:                print('addRequired',       end='')
            else:
                if is_single(child): print('addSingle',         end='')
                else:                print('add',               end='')
            print('("' + child.name() + '", self.' + child.name() + '().definition())')

    print(indent() + 'self._definition = _obj')
    print(indent() + 'return self._definition')
    indent_level -= 1

# - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -

def write_class(node):
    global indent_level
    print('\n' + indent() + 'class ' + node.name() + ':')
    indent_level += 1
    write_initialize_method(node)
    write_definition_method(node)
    write_createfrom_method(node)
    for child in node:
        if is_object(child) or is_id_param(child): write_class(child)
    indent_level -= 1

def write_enums(node):
    cols = 8
    decl = node.name() + ' = ['
    vals = node.child_by_name('value')
    for i in range(0, len(vals), cols):
        row_values = vals[i:i + cols]
        row_output = ', '.join(f'"{item}"' for item in row_values)
        row_prefix = '\n' + decl if i == 0 else str(' ' * len(decl))
        row_suffix = ',' if i + cols < len(vals) else ']'
        print(row_prefix + row_output + row_suffix)

# - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -

def write_database(schema_root):
    print('from wasp import *')
    print('from Database import *')
    for child in schema_root:
        if is_object(child): write_class(child)
        elif is_list(child): write_enums(child)

# - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -

if __name__ == '__main__':
    if len(sys.argv) != 2:
        print('Usage: ' + __file__ + ' /path/to/schema')
        sys.exit(1)
    if not (schema := Interpreter(Syntax.SON, path=sys.argv[1])):
        print('Parse errors:', *schema.parseDiagnostics(), sep='\n')
        sys.exit(1)
    write_database(schema.root())
