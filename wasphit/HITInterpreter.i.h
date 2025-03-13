#ifndef WASP_HITINTERPRETER_I_H
#define WASP_HITINTERPRETER_I_H

#include "waspcore/wasp_bug.h"

template<class S>
HITInterpreter<S>::HITInterpreter(std::ostream& err) : Interpreter<S>(err)
    , m_parent(nullptr)
    , mHasFile(false)
{
     this->m_decorative_node_types = {wasp::DECL,
                                    wasp::TERM,
                                    wasp::ASSIGN,
                                    wasp::OVERRIDE_ASSIGN,
                                    wasp::COMMENT,
                                    wasp::IDENTIFIER,
                                    wasp::OBJECT_TERM,
                                    wasp::DOT_SLASH,        // sub block component '[./subblock]'
                                    wasp::SEMICOLON,        // ;
                                    wasp::COLON,
                                    wasp::QUOTE,     // delimits arrays, e.g., ' 1 2 3 '
                                    wasp::LBRACKET,  // [
                                    wasp::RBRACKET,  // ]
                                    wasp::BLANK_LINE};
}
template<class S>
HITInterpreter<S>::~HITInterpreter()
{
}

template<class S>
HITInterpreter<S>* HITInterpreter<S>::create_nested_interpreter(Interpreter<S>* parent)
{
    wasp_require(parent);
    auto* interp = new HITInterpreter<S>(parent->error_stream());
    wasp_insist(dynamic_cast<HITInterpreter<S>*>(parent) != nullptr,
        "parent interpreter must be the same type");
    interp->m_parent = dynamic_cast<HITInterpreter<S>*>(parent);

    // Make sure the nested interpreter knows to search relative from
    // the directory from which it is being included
    interp->search_paths().push_back(wasp::dir_name(parent->stream_name()));
    return interp;
}

template<class S>
bool HITInterpreter<S>::parse(std::istream& in,
                                 std::size_t   startLine,
                                 std::size_t   startColumn)
{
    std::string name = Interpreter<S>::stream_name();
    if (name.empty()) name = "stream input";
    return Interpreter<S>::template parse_impl<HITParser>(
        in, name, startLine, startColumn);
}
template<class S>
bool HITInterpreter<S>::parseFile(const std::string& filename, size_t line)
{
    std::ifstream in(filename.c_str());
    if (!in.good())
    {
        Interpreter<S>::error_diagnostic()
            << position(&filename)
            << " is either inaccessible or doesn't exist! Unable to read."
            << std::endl;
        return false;
    }
    return parseStream(in, filename, line);
}
#endif
