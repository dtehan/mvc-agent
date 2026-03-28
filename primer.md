# Setup
Need to be on the VPN

uv run teradata-mcp-server --mcp_transport streamable-http --mcp_host 127.0.0.1 --mcp_port 8001 --auth_mode none --database_uri "teradata://data_scientist:password@44.232.94.89:1025/data_scientist" --profile all

claude --dangerously-skip-permissions


# Prompt for agent creation
Let's create an agent that is going to analyse a database for multi-value compression (MVC) oppotunities. If the database name is not provided, the agent should ask the user the name of their database. IMPORTANT: Study the documents that have been provided by my subject matter expert in the ./context directory to understand how to perform multi-value compression analysis, please use these.  The objective of this agent is to provide recommendations for multi-value compression based on the analysis of the database. The agent should provide recommendations as a Teradata script. Ask any clarifying questions you may have before building the agent.

# Prompts for agent execution
What are my largest databases and how many tables do they contain?

lets run the Multi Value Compression (MVC) agent against the afs database 


# Looms
cd ~/Code/loom

file:///Users/Daniel.Tehan/.loom/looms.yaml
mcp:
    servers:
        localteradatamcp:
            transport: streamable-http
            url: http://127.0.0.1:8001/mcp/
            enabled: true
            enable_sessions: true    # Session IDs for state management
            enable_resumption: true  # Fault tolerance with event replay
            env:
                DATABASE_URI: "teradata://data_scientist:password@44.232.94.89:1025/data_scientist"

 looms serve

# loom
cd ~/Code/MVC Agent

tar -cf mvc.tar.gz context/

loom artifacts upload mvc.tar.gz --purpose "MVC" --tags MVC,compression

loom --thread weaver

## Prompt
Let's create an agent that is going to analyse a database for multi-value compression (MVC) oppotunities. If the database name is not provided, the agent should ask the user the name of their database. IMPORTANT: Study the MVC artifacts provided by my subject matter expert in to understand how to perform multi-value compression analysis, please use these. The objective of this agent is to provide recommendations for multi-value compression based on the analysis of the database. The agent should provide recommendations as a Teradata script.  Can you ensure that the table processing is done in parallel with subagents. Ask any clarifying questions you may have before building the agent.


loom --thread parallel-compression-analysis 

lets perform the analysis on the afs database

