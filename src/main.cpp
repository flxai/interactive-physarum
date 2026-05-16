#include "ofMain.h"
#include "ofApp.h"

#include <cctype>
#include <iostream>
#include <memory>
#include <string>

// License Creative Commons Attribution-NonCommercial-ShareAlike 3.0 Unported License
// by Etienne Jacob

// Crediting:
// Work derived 36 Points by Sage Jenson (mxsage) but with a different implementation.
// Before studying mxsage's code I already had a physarum implementation (already inspired by their work),
// I modified it to use the most important aspects of their algorithm in 36 Points.

// This project is using counters on pixels and this is different.
// It's using the set of parameters from 36 Points, some points work well, some don't, I had to tune stuff and I kept what worked.
// It's introducing spatial interpolation between points and a lot of interaction features.


namespace
{
int pointIndexFromArgument(const std::string& argument, int numberOfPoints)
{
    if(argument.size() != 1)
    {
        return -1;
    }

    const char pointLetter = static_cast<char>(std::toupper(static_cast<unsigned char>(argument[0])));
    const int pointIndex = pointLetter - 'A';

    if(pointIndex < 0 || pointIndex >= numberOfPoints)
    {
        return -1;
    }

    return pointIndex;
}

void printUsage(const char* programName, int numberOfPoints)
{
    const char lastPoint = static_cast<char>('A' + numberOfPoints - 1);

    std::cerr << "Usage: " << programName << " [PEN_POINT [BACKGROUND_POINT]]\n"
              << "Point letters must be A-" << lastPoint << ". If BACKGROUND_POINT is omitted, "
              << "PEN_POINT is used for both slots.\n";
}
}

//========================================================================
int main(int argc, char* argv[]){
    auto app = std::make_unique<ofApp>();
    const int numberOfPoints = app->pointsDataManager.getNumberOfPoints();
    int penPointIndex = numberOfPoints - 1;
    int backgroundPointIndex = numberOfPoints - 1;

    if(argc > 3)
    {
        printUsage(argv[0], numberOfPoints);
        return 1;
    }

    if(argc >= 2)
    {
        penPointIndex = pointIndexFromArgument(argv[1], numberOfPoints);
        if(penPointIndex < 0)
        {
            std::cerr << "Invalid pen point: " << argv[1] << "\n";
            printUsage(argv[0], numberOfPoints);
            return 1;
        }

        backgroundPointIndex = penPointIndex;
    }

    if(argc == 3)
    {
        backgroundPointIndex = pointIndexFromArgument(argv[2], numberOfPoints);
        if(backgroundPointIndex < 0)
        {
            std::cerr << "Invalid background point: " << argv[2] << "\n";
            printUsage(argv[0], numberOfPoints);
            return 1;
        }
    }

    if(!app->setInitialPoints(penPointIndex, backgroundPointIndex))
    {
        std::cerr << "Could not set initial points.\n";
        return 1;
    }

    // Uses compute shaders which are only supported since
    // openGL 4.3
    ofGLWindowSettings settings;
    settings.setGLVersion(4,3);
    settings.setSize(1024,576);
    settings.windowMode = OF_FULLSCREEN;
    ofCreateWindow(settings);

    ofRunApp(app.release());
}
