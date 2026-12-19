#include <iostream>

#ifndef HELLO_VERSION
#define HELLO_VERSION "dev"
#endif

int main() {
    std::cout << "Hello, world! (version " << HELLO_VERSION << ")\n";
    return 0;
}
