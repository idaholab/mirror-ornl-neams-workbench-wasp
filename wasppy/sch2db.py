import sys
from dataclasses import dataclass
from collections import defaultdict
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

def is_existsin(node):
    return node.name() == 'ExistsIn'

def is_uniqueness(node):
    return node.name() == 'ChildUniqueness'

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

def is_int(value):
    if value is None: return False
    try: int(value)
    except ValueError: return False
    return True

def get_occ_attrs(node):
    occ_attrs = ''
    for rule in ['MinOccurs', 'MaxOccurs']:
        if len(node[rule]) > 0:
            rule_val = str(node[rule][0])
            if is_int(rule_val):
                occ_attrs += ', ' + rule + '=' + rule_val
    return occ_attrs

def get_val_occ_attrs(node):
    if len(node.value) > 0: return get_occ_attrs(node.value[0])
    else:                   return ''

def get_range_attr(node, rule):
    rule_val = ''
    if len(node.value) > 0 and len(node.value[0][rule]) > 0:
        rule_val = str(node.value[0][rule][0])
    elif len(node[rule]) > 0:
        rule_val = str(node[rule][0])
    if is_number(rule_val): return ', ' + rule + '=' + rule_val
    else:                   return ''

def get_enums_attr(node):
    rule_val = None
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

def has_existsin(node):
    if (len(node.value) > 0 and len(node.value[0].ExistsIn) > 0 or
        len(node.ExistsIn) > 0): return True
    return False

def get_quote(val_type, str_val):
    if   val_type == 'Int'  and is_int(str_val):    quote = ''
    elif val_type == 'Real' and is_number(str_val): quote = ''
    else:                                           quote = '"'
    return quote

def get_def_attr(node):
    if has_existsin(node): return ''
    rule_val = ''
    if len(node.value) > 0 and len(node.value[0].InputDefault) > 0:
        rule_val = str(node.value[0].InputDefault[0])
    elif len(node.InputDefault) > 0:
        rule_val = str(node.InputDefault[0])
    rule_val = rule_val.strip(' "\'\n\t')
    def_attr = ''
    if len(rule_val) > 0:
        val_type = get_val_type(node)
        if (not is_val(node) and not is_val_single(node) or
                is_val(node) and not is_single(node)):
            val_list = ''
            for item in rule_val.split():
                quote = get_quote(val_type, item)
                val_list += quote + item + quote + ', '
            def_val = '[' + val_list[:-2] + ']'
        else:
            quote = get_quote(val_type, rule_val)
            def_val = quote + rule_val + quote
        def_attr = ', Default=' + def_val
    return def_attr

# - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -

def write_initialize_method(node):
    global indent_level
    print(indent() + 'def __init__(self, params=None):')
    indent_level += 1
    print(indent() + 'self._definition = None')
    for child in node:
        if not is_dec_or_rule(child):
            print(indent() + 'self.' + child.name() + ' = None')
    indent_level -= 1

# - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -

def write_createfrom_method(node):
    global indent_level
    print(indent() + 'def createFrom(self, dr:DeserializedResult):')
    indent_level += 1
    print(indent() + 'result = self.__class__()')

    for child in node:

        if is_id(child) or is_param_val(child):
            # - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -
            # if dr["id"] is not None: result._id = dr["id"]
            # or
            # if dr["value"] is not None: result._value = dr["value"]
            # - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -
            print(indent() + 'if dr["' + child.name() + '"] is not None:')
            indent_level += 1
            print(indent() + 'result.' + child.name() + ' = dr["' + child.name() + '"]')
            indent_level -= 1

        elif is_param(child):
            # - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -
            # if len(dr["param_name"]) > 0:
            #     result._param_name = dr["param_name"].value()
            #     or
            #     result._param_name = dr["param_name"].valuelist()
            #     or
            #     result._param_name = [it.value() for it in dr["param_name"]]
            #     or
            #     result._param_name = [it.valuelist() for it in dr["param_name"]]
            # - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -
            print(indent() + 'if len(dr["' + child.name() + '"]) > 0:')
            indent_level += 1
            value_access = 'value' if is_val_single(child) else 'valuelist'
            print(indent() + 'result.' + child.name() + ' = ', end='')
            if is_single(child):
                print('dr["' + child.name() + '"].' + value_access + '()')
            else:
                print('[it.' + value_access + '() for it in dr["' + child.name() + '"]]')
            indent_level -= 1

        elif is_object(child) or is_id_param(child):
            # - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -
            # if len(dr["subobj"]) > 0:
            #     result._subobj = self.subobj().createFrom(dr["subobj"])
            #     or
            #     result._subobj = [self.subobj().createFrom(it) for it in dr["subobj"]]
            # - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -
            print(indent() + 'if len(dr["' + child.name() + '"]) > 0:')
            indent_level += 1
            if is_single(child):
                print(indent() + 'result.' + child.name() + ' = self._' + child.name()
                      + '().createFrom(dr["' + child.name() + '"])')
            else:
                print(indent() + 'result.' + child.name() + ' = [self._' + child.name()
                      + '().createFrom(it) for it in dr["' + child.name() + '"]]')
            indent_level -= 1

    print(indent() + 'return result')
    indent_level -= 1

# - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -

def write_definition_method(node, exists, uniques):
    global indent_level
    print(indent() + 'def definition(self):')
    indent_level += 1
    print(indent() + 'if self._definition is not None: return self._definition')
    print(indent() + '_obj = InputObject(' + get_desc_attr(node)[2:] + ')')

    for child in node:

        if is_id(child) or is_param_val(child):
            # - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -
            # _obj.create("id", (Min,Max)Occurs=X, (Min,Max)Val(Exc,Inc)=Y, Action=store(Int,Float,Str)) or
            # _obj.create("value", (Min,Max)Occurs=X, (Min,Max)Val(Exc,Inc)=Y, Action=store(Int,Float,Str))
            # - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -
            print(indent() + '_obj.create("' + child.name()
                  + '"' + get_occ_attrs(child) + get_val_attrs(child)
                  + get_def_attr(child) + get_val_store(child) + ')')

        elif is_param(child):
            # - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -
            # _obj.create("param_name", (Min,Max)Occurs=X, Default=Z, Desc="Description") \
            #     .create("value", (Min,Max)Occurs=X, (Min,Max)Val(Exc,Inc)=Y, Action=store(Int,Float,Str))
            # - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -
            print(indent() + '_obj.create("' + child.name()
                  + '"' + get_occ_attrs(child) + get_def_attr(child)
                  + get_desc_attr(child) + ') \\')
            indent_level += 1
            print(indent() + '.create("value"'
                  + get_val_occ_attrs(child) + get_val_attrs(child)
                  + get_val_store(child) + ')')
            indent_level -= 1

        elif is_object(child) or is_id_param(child):
            # - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -
            # _obj.add("subobj", self._subobj().definition(), (Min,Max)Occurs=X)
            # - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -
            print(indent() + '_obj.add("' + child.name()
                  + '", self._' + child.name() + '().definition()'
                  + get_occ_attrs(child) + ')')

    if exists_info_list := exists.get(node._nodeview.path()):
        # - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -
        # _obj.addExistsConstraint(ExistsConstraint( \
        #     [ "path/to/terminal/object/source" ], \
        #     target=[ "path/to/terminal/object/01", \
        #              "path/to/terminal/object/02", \
        #              "path/to/terminal/object/03", \
        #              "path/to/terminal/object/04" ], \
        #     discrete=[ "extra_01", "extra_02", *ref_01, *ref_02 ]))
        # - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -
        for exists_info in exists_info_list:
            print(indent() + '_obj.addExistsConstraint(ExistsConstraint( \\')
            indent_level += 1
            print(indent() + '[ "' + exists_info.source + '" ], \\')
            paths = ''
            for target_path in exists_info.targets:
                paths += indent() + str(' ' * 9) + '"' + target_path + '", \\\n'
            paths = paths[len(indent()) + 9 : -4]
            print(indent() + 'target=[ ' + paths + ' ]', end='')
            if not any([exists_info.extras, exists_info.refs]): print('))')
            else:
                print(', \\')
                discrete_values = ''
                for extra_value in exists_info.extras:
                    discrete_values += '"' + extra_value + '", '
                for ref_value in exists_info.refs:
                    discrete_values += '*' + ref_value + ', '
                print(indent() + 'discrete=[ ' + discrete_values[:-2] + ' ]))')
            indent_level -= 1

    if unique_rule_list := uniques.get(node._nodeview.path()):
        # - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -
        # _obj.addUniqueConstraint([ "path/to/terminal/object/01", \
        #                            "path/to/terminal/object/02", \
        #                            "path/to/terminal/object/03", \
        #                            "path/to/terminal/object/04" ])
        # - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -
        for unique_rule in unique_rule_list:
            print(indent() + '_obj.addUniqueConstraint(', end='')
            paths = ''
            for unique_path in unique_rule:
                paths += indent() + str(' ' * 27) + '"' + unique_path + '", \\\n'
            paths = paths[len(indent()) + 27 : -4]
            print('[ ' + paths + ' ])')

    print(indent() + 'self._definition = _obj')
    print(indent() + 'return self._definition')
    indent_level -= 1

# - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -

def write_class(node, exists, uniques):
    global indent_level
    print('\n' + indent() + 'class _' + node.name() + ':')
    indent_level += 1
    write_initialize_method(node)
    write_definition_method(node, exists, uniques)
    write_createfrom_method(node)
    for child in node:
        if is_object(child) or is_id_param(child):
            write_class(child, exists, uniques)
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

@dataclass
class exists_info:
    source: str
    targets: list
    extras: list
    refs: list

def first_no_backtrack_index(path):
    for index, char in enumerate(path):
        if char not in ['.', '/']:
            return index

def nth_slash_from_end_index(path, n):
    count = 0
    for index, char in enumerate(reversed(path)):
        if char == '/':
            count += 1
            if count == n: return len(path) - 1 - index

def nth_slash_from_beg_index(path, n):
    count = 0
    for index, char in enumerate(path):
        if char == '/':
            count += 1
            if count == n: return index

def convert_abs_to_rel_paths(sch_context, sch_targets):
    for i in range(len(sch_targets)):
        target_path = sch_targets[i]
        if len(target_path) > 0 and target_path[0] == '/':
            backtrack_count = sch_context.count('/') - 1
            one_level_index = nth_slash_from_beg_index(target_path, 2)
            target_path_beg = str('../' * backtrack_count)
            target_path_end = target_path[one_level_index + 1:]
            sch_targets[i] = target_path_beg + target_path_end

def convert_exists_and_store(sch_context, sch_targets, sch_extras, sch_refs, exists):

    most_backtracks = 0
    for target_path in sch_targets:
        non_backtrack_i = first_no_backtrack_index(target_path)
        backtracks_path = target_path[:non_backtrack_i]
        this_backtracks = backtracks_path.count('../')
        if this_backtracks > most_backtracks: most_backtracks = this_backtracks

    slash_end_index = nth_slash_from_end_index(sch_context, most_backtracks)
    db_context = sch_context[:slash_end_index]
    db_source  = sch_context[slash_end_index+1:]
    # source paths must be to terminal nodes so add value level if needed
    if not (db_source in ['id', 'value'] or db_source.endswith(('/id', '/value'))):
        db_source += '/value'

    db_targets = []
    for target_path in sch_targets:
        non_backtrack_i = first_no_backtrack_index(target_path)
        backtracks_path = target_path[:non_backtrack_i]
        this_backtracks = backtracks_path.count('../')
        levels_to_reuse = most_backtracks - this_backtracks
        slash_beg_index = nth_slash_from_beg_index(db_source, levels_to_reuse)
        slash_beg_index = 0 if slash_beg_index is None else slash_beg_index
        db_target_beg = db_source[:slash_beg_index]
        db_target_mid = '/' if db_target_beg else ''
        db_target_end = target_path[non_backtrack_i:]
        db_target = db_target_beg + db_target_mid + db_target_end
        # target paths must be to terminal nodes so add value level if needed
        if not (db_target in ['id', 'value'] or db_target.endswith(('/id', '/value'))):
            db_target += '/value'
        db_targets.append(db_target)

    exists[db_context].append(exists_info(db_source, db_targets, sch_extras, sch_refs))

def convert_unique_and_store(sch_context, sch_paths, uniques):
    db_paths = []
    for db_path in sch_paths:
        # unique paths should not reference parent context so error if needed
        assert not db_path.startswith("../"), \
            'ChildUniqueness path "' + db_path + '" references parent context'
        # unique paths must be to terminal nodes so add value level if needed
        if not (db_path in ['id', 'value'] or db_path.endswith(('/id', '/value'))):
            db_path += '/value'
        # context must map to class so fix paths if class will not be created
        if db_path == 'value' and len(sch_paths) == 1:
            parent_end_index = nth_slash_from_end_index(sch_context, 1)
            db_context = sch_context[:parent_end_index]
            db_path    = sch_context[parent_end_index+1:] + '/value'
        else: db_context = sch_context
        db_paths.append(db_path)
    uniques[db_context].append(db_paths)

def gather_context_rules(node, exists = defaultdict(list), uniques = defaultdict(list)):
    for child in node:
        if is_existsin(child):
            sch_context = node._nodeview.path()
            sch_targets = [str(val) for val in child.child_by_name('value')]
            sch_extras  = [str(val) for val in child.child_by_name('EXTRA')]
            sch_refs    = [str(val) for val in child.child_by_name('EXTRAREF')]
            convert_abs_to_rel_paths(sch_context, sch_targets)
            convert_exists_and_store(sch_context, sch_targets, sch_extras, sch_refs, exists)
        elif is_uniqueness(child):
            sch_context = node._nodeview.path()
            sch_paths = [str(val) for val in child.child_by_name('value')]
            convert_unique_and_store(sch_context, sch_paths, uniques)
        if not is_dec_or_rule(child): gather_context_rules(child, exists, uniques)
    return exists, uniques

# - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -

def write_database(schema_root):
    print('from wasp import *')
    print('from Database import *')
    exists, uniques = gather_context_rules(schema_root)
    for child in schema_root:
        if is_object(child): write_class(child, exists, uniques)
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
