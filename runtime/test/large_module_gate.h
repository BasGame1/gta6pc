// A worker of vk_pipeline_check used to take the next module and wait in the gate when it was large and didn't fit,
// leaving smaller modules untaken behind it. LargeModuleQueue puts an unadmitted large module back so the worker
// takes the next module, serving oldest waiting modules first once the gate has room.
#pragma once

#include "../src/large_module_gate.h"

#include <cstddef>
#include <cstdint>
#include <deque>
#include <mutex>
#include <optional>
#include <utility>

namespace leonida {

class LargeModuleQueue {
public:
    struct Claim {
        size_t index = 0;
        std::optional<LargeModuleGate::Ticket> ticket;
    };

    LargeModuleQueue(LargeModuleGate& gate, size_t count) : gate_(gate), count_(count) {}

    std::optional<Claim> take() {
        std::lock_guard<std::mutex> g(mu_);
        if (!waiting_.empty()) {
            const auto [index, estimate] = waiting_.front();
            if (gate_.admits(estimate) || next_ == count_) {
                Claim claim{index, std::nullopt};
                claim.ticket.emplace(gate_, estimate);
                waiting_.pop_front();
                return claim;
            }
        }
        if (next_ == count_) return std::nullopt;
        return Claim{next_++, std::nullopt};
    }

    bool admit(Claim& claim, uint64_t estimate) {
        if (claim.ticket) return true;
        std::lock_guard<std::mutex> g(mu_);
        if (waiting_.empty() && gate_.admits(estimate)) {
            claim.ticket.emplace(gate_, estimate);
            return true;
        }
        waiting_.emplace_back(claim.index, estimate);
        return false;
    }

private:
    LargeModuleGate& gate_;
    const size_t count_;
    std::mutex mu_;
    size_t next_ = 0;
    std::deque<std::pair<size_t, uint64_t>> waiting_;
};

}  // namespace leonida
