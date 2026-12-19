// sim_main.cpp - used only for "make ... COV=on" builds.
// Identical to the main() that Verilator --binary generates, plus one line:
// Verilator 5.020's generated main never writes coverage.dat.
#include "verilated.h"
#include "verilated_cov.h"
#include "Vtb_core.h"

int main(int argc, char** argv, char**) {
    Verilated::debug(0);
    const std::unique_ptr<VerilatedContext> contextp{new VerilatedContext};
    contextp->traceEverOn(true);
    contextp->commandArgs(argc, argv);

    const std::unique_ptr<Vtb_core> topp{new Vtb_core{contextp.get()}};

    while (!contextp->gotFinish()) {
        topp->eval();
        if (!topp->eventsPending()) break;
        contextp->time(topp->nextTimeSlot());
    }

    topp->final();
    contextp->coveragep()->write("coverage.dat");   // <- the only addition
    return 0;
}
