#ifndef WASP_TOMLNODE_VIEW_I_H
#define WASP_TOMLNODE_VIEW_I_H
template<class NV>
TOMLNodeView& TOMLNodeView::operator=(const NV& b)
{
    m_node_index = b.node_index();
    m_pool       = b.node_pool();
    return *this;
}
template<class T>
std::size_t TOMLNodeView::to_vector(std::vector<T>& v, bool* ok)
{
    wasp_require(!this->is_null());

    DefaultFillerInterpreter fill(this->m_pool->error_stream());
    
    fill.stream_name() = this->m_pool->stream_name();

    std::stringstream str;

    // these will be updated by the to_string_recursive
    size_t last_line = this->line();
    size_t last_col = this->column();
    std::vector<wasp::NODE> filter = {wasp::INTEGER, wasp::REAL, wasp::STRING, wasp::VALUE, wasp::QUOTED_STRING};
    wasp::to_string_recursive(*this, str, filter, last_line, last_col);

    bool is_ok = fill.parse(str, this->line(), this->column());
    if (ok) *ok = is_ok;
    if (!is_ok)
    {
        for (auto d: fill.error_diagnostics())
        {
            this->m_pool->error_diagnostics().push_back(d);
        }
        return 0;
    } 

    return fill.fill(v);
}
#endif