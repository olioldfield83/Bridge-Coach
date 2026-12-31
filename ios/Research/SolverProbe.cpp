// Standalone experiment only. No DDS files are included in Bridge Coach.
#include <api/dds_c_api.h>
#include <iostream>

int main() {
    InitializeStaticMemory();
    auto ctx = dds_c_create_solvercontext_default();
    if (!ctx) return 1;
    int failures = 0;
    auto check = [&](const char* name, const Deal& deal, int expected) {
        FutureTricks result{};
        const int status = dds_c_solve_board(ctx, &deal, -1, 1, 1, &result);
        const bool ok = status == RETURN_NO_FAULT && result.cards == 1 &&
                        result.score[0] == expected;
        std::cout << name << " status=" << status << " cards=" << result.cards
                  << " score=" << result.score[0] << " expected=" << expected << '\n';
        if (!ok) ++failures;
    };

    // South leads the ace of spades. East can ruff only when hearts are trumps.
    Deal last{};
    last.first = 2;
    last.remainCards[0][0] = 1u << 3;
    last.remainCards[1][1] = 1u << 2;
    last.remainCards[2][0] = 1u << 14;
    last.remainCards[3][0] = 1u << 4;
    last.trump = 4;
    check("NT", last, 1);
    last.trump = 1;
    check("hearts", last, 0);

    // West is next. The same trick is now evaluated from East-West's side.
    last.remainCards[2][0] = 0;
    last.currentTrickSuit[0] = 0;
    last.currentTrickRank[0] = 14;
    check("partial-hearts", last, 1);
    last.trump = 4;
    check("partial-NT", last, 0);

    // Each player holds one entire suit. North leads all 13 spades in NT.
    Deal full{};
    for (int seat = 0; seat < 4; ++seat) full.remainCards[seat][seat] = 0x7ffcu;
    full.trump = 4;
    check("full-NT", full, 13);
    full.trump = 1;
    check("full-hearts", full, 0);
    // Only use synthetic data here. Build DDS with DDS_NO_DUMP_ON_ERROR.
    full.trump = 5;
    FutureTricks invalid{};
    const int status = dds_c_solve_board(ctx, &full, -1, 1, 1, &invalid);
    std::cout << "invalid strain status=" << status << '\n';
    if (status != RETURN_TRUMP_WRONG) ++failures;
    dds_c_destroy_solvercontext(ctx);
    FreeMemory();
    return failures == 0 ? 0 : 1;
}
