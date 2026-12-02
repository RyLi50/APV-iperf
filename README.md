Pitt CS1980 Fall 2026
Surreality 2: Real-Time Wi-Fi Analytics and Channel State Monitoring for Apple Vision Pro
Group Members: Ryan Liang, Christian Messam, Nickie Fornaser, Greg B

IperfVision.swift v2: This version of the IperfVision App works in conjunction with my linking/UI app on the external device (Mac/PC). 
Server goes on the Apple Vision Pro (APV), and the Client is on the Laptop.
Laptop (client) sends test data package (with iperf) to the APV -> AVP collects the speed at which data was sent and received (over 10 seconds) ->
These values are then sent BACK to the client side (laptop) and written to a json file called APV_reading.json at the default path ~/Library/Containers/com.jacobbiehlpersonalteam.IperfVision/Data/Documents/

This json is then used by my linking program for the interpolation of the data (found at the repo: ) and to be then passed on to our UI for the technicians. 
