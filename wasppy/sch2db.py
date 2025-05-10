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
    if value is None:
        return False
    try:
        float(value)
        return True
    except ValueError:
        return False

def get_val_attrs(node):
    val_attrs = ''
    # - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -
    rule_val = None
    if len(node.value) > 0 and len(node.value[0].MinValInc) > 0:
        rule_val = str(node.value[0].MinValInc[0])
    elif len(node.MinValInc) > 0:
        rule_val = str(node.MinValInc[0])
    if is_number(rule_val):
        val_attrs += ', MinValInc=' + rule_val
    # - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -
    rule_val = None
    if len(node.value) > 0 and len(node.value[0].MinValExc) > 0:
        rule_val = str(node.value[0].MinValExc[0])
    elif len(node.MinValExc) > 0:
        rule_val = str(node.MinValExc[0])
    if is_number(rule_val):
        val_attrs += ', MinValExc=' + rule_val
    # - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -
    rule_val = None
    if len(node.value) > 0 and len(node.value[0].MaxValInc) > 0:
        rule_val = str(node.value[0].MaxValInc[0])
    elif len(node.MaxValInc) > 0:
        rule_val = str(node.MaxValInc[0])
    if is_number(rule_val):
        val_attrs += ', MaxValInc=' + rule_val
    # - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -
    rule_val = None
    if len(node.value) > 0 and len(node.value[0].MaxValExc) > 0:
        rule_val = str(node.value[0].MaxValExc[0])
    elif len(node.MaxValExc) > 0:
        rule_val = str(node.MaxValExc[0])
    if is_number(rule_val):
        val_attrs += ', MaxValExc=' + rule_val
    # - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -
    rule_val = None
    if len(node.value) > 0 and len(node.value[0].ValEnums) > 0:
        rule_val = node.value[0].ValEnums[0]
    elif len(node.ValEnums) > 0:
        rule_val = node.ValEnums[0]
    if rule_val is not None and len(rule_val) > 0:
        val_attrs += ', Enums=['
        for enum in rule_val:
            if not enum.isDecorative():
                val_attrs += '"' + str(enum) + '", '
        val_attrs = val_attrs[:-2] + ']'
    # - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -
    return val_attrs

def get_val_store(node):
    val_type = None
    if len(node.value) > 0 and len(node.value[0].ValType) > 0:
        val_type = str(node.value[0].ValType[0])
    elif len(node.ValType) > 0:
        val_type = str(node.ValType[0])
    if   val_type == 'Int':  val_store = 'Int'
    elif val_type == 'Real': val_store = 'Float'
    else:                    val_store = 'Str'
    return ', Action=store' + val_store

# - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -

def write_initialize_method(node):
    global indent_level
    print(indent() + 'def __init__(self, params=None):')
    indent_level += 1
    print(indent() + 'self.Definition = None')
    print(indent() + '# TODO: add variable initialization with defaults')
    indent_level -= 1

# - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -

def write_createfrom_method(node):
    global indent_level
    print(indent() + 'def createFrom(self, do:"DeserializedObject"):')
    indent_level += 1
    print(indent() + 'result = self.__class__()')
    print(indent() + '# TODO: add variable setting from user input data')
    print(indent() + 'return result')
    indent_level -= 1

# - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -

def write_definition_method(node):
    global indent_level
    print(indent() + 'def definition(self):')
    indent_level += 1
    print(indent() + 'if self.Definition is not None: return self.Definition')
    print(indent() + '_obj = InputObject(' + get_desc_attr(node)[2:] + ')')

    for child in node:

        if is_dec_or_rule(child): continue

        elif is_id(child):
            # - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -
            # _obj.createRequiredSingle("id", Desc="Description")
            # - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -
            print(indent() + '_obj.', end='')
            if is_required(child): print('createRequiredSingle', end='')
            else:                  print('createSingle',         end='')
            print('("id"' + get_val_attrs(child) + get_val_store(child) + ')')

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

        elif is_id_param(child):
            # - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -
            # _param_name = _obj.createSingle("param_name", Desc="Description")
            # - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -
            print(indent() + '_' + child.name() + ' = _obj.', end='')
            if is_required(child):
                if is_single(child): print('createRequiredSingle', end='')
                else:                print('createRequired',       end='')
            else:
                if is_single(child): print('createSingle',         end='')
                else:                print('create',               end='')
            print('("' + child.name() + '"' + get_desc_attr(child) + ')')

            # - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -
            # _param_name.createRequiredSingle("id", Desc="Description")
            # - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -
            print(indent() + '_' + child.name() + '.', end='')
            if is_required(child.id[0]): print('createRequiredSingle', end='')
            else:                        print('createSingle',         end='')
            print('("id"' + get_val_attrs(child.id[0]) + get_val_store(child.id[0]) + ')')

            # - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -
            # _param_name.createRequiredSingle("value")
            # - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -
            print(indent() + '_' + child.name() + '.', end='')
            if is_val_single(child): print('createRequiredSingle', end='')
            else:                    print('createRequired',       end='')
            print('("value"' + get_val_attrs(child) + get_val_store(child) + ')')

        elif is_object(child):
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

    print(indent() + 'self.Definition = _obj')
    print(indent() + 'return self.Definition')
    indent_level -= 1

# - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -

def write_class(node):
    global indent_level
    print('\n' + indent() + 'class ' + node.name() + ':')
    indent_level += 1
    write_initialize_method(node)
    write_createfrom_method(node)
    write_definition_method(node)
    for child in node:
        if is_object(child): write_class(child)
    indent_level -= 1

# - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -

def write_database(schema_root):
    print('from wasp import *')
    print('from Database import *')
    for child in schema_root:
        if child.name() == 'EndOfSchema': break
        if is_object(child): write_class(child)

# - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -

if __name__ == '__main__':
    if len(sys.argv) != 2:
        print('Usage: ' + __file__ + ' /path/to/schema')
        sys.exit(1)
    if not (schema := Interpreter(Syntax.SON, path=sys.argv[1])):
        print('Parse errors:', *schema.parseDiagnostics(), sep='\n')
        sys.exit(1)
    write_database(schema.root())
