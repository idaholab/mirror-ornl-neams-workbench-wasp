
#include "wasphit/HITInterpreter.h"
#include "wasphit/HITNodeView.h"
#include <iostream>
#include <string>
#include <limits>
#include <cmath>
#include <vector>
#include <algorithm>

#include "waspcore/utils.h"
#include "waspcore/version.h"
#include "waspcore/wasp_bug.h"

using namespace wasp;

int main(int argc, char* argv[])
{
    if (argc == 2 &&
        (std::string(argv[1]) == "-v" || std::string(argv[1]) == "--version"))
    {
        std::cout << wasp_version_info::name << " "
                  << wasp_version_info::full_version << std::endl;
        return 0;
    }

    if (argc == 1)
    {
        std::cout << "Workbench Analysis Sequence Processor (WASP)" << std::endl
                  << argv[0]
                  << " : An application for summarizing HIT formatted input."
                  << std::endl;
        std::cout << " Usage : " << argv[0] << " path/to/HIT/formatted/input"
                  << std::endl;
        std::cout << " Usage : " << argv[0]
                  << " --version\t(print version info)" << std::endl;
        return 1;
    }
    for (int j = 1; j < argc; ++j)
    {
        std::stringstream     errors;
        DefaultHITInterpreter interpreter(errors);
        wasp_timer(parse_time);
        wasp_timer_start(parse_time);
        bool parsed = interpreter.parseFile(argv[j]);
        wasp_timer_stop(parse_time);
        wasp_timer_block(std::cout
                         << "Parse Timer duration: " << parse_time.duration()
                         << " nanoseconds with " << parse_time.intervals()
                         << " invervals" << std::endl);
        if (!parsed)
        {
            std::cout << errors.str() << std::endl;
            return -1;
        }

        std::cout << "Summary for '" << argv[j] << "'" << std::endl;
        ParseTreeStats stats;
        wasp_timer(tree_summary_time);
        wasp_timer_start(tree_summary_time);
        HITNodeView root = interpreter.root();
        calculateParseTreeStatistics(root, stats);
        wasp_timer_stop(tree_summary_time);
        wasp_timer_block(std::cout
                         << "Tree Summary Timer duration: " << tree_summary_time.duration()
                         << " nanoseconds with " << tree_summary_time.intervals()
                         << " invervals" << std::endl);
        stats.print(std::cout);
    }

    return 0;
}
